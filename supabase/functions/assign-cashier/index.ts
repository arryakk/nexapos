import { createClient, SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

class HttpError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

async function requireCaller(
  req: Request,
  allowedRoles: string[],
): Promise<{ userId: string; role: string; storeId: string; adminClient: SupabaseClient }> {
  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!supabaseUrl || !serviceRoleKey) {
    throw new HttpError(500, 'Server misconfiguration: missing Supabase secrets');
  }

  const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '').trim();
  if (!token) throw new HttpError(401, 'Missing Authorization bearer token');

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: userData, error: userErr } = await adminClient.auth.getUser(token);
  if (userErr || !userData?.user) throw new HttpError(401, 'Invalid or expired session token');

  const { data: profile, error: profErr } = await adminClient
    .from('profiles')
    .select('id, role, store_id, is_active')
    .eq('id', userData.user.id)
    .single();

  if (profErr || !profile) throw new HttpError(403, 'Caller profile not found');
  if (!profile.is_active) throw new HttpError(403, 'Akun pemanggil tidak aktif');
  if (!profile.store_id) throw new HttpError(403, 'Pemanggil belum terhubung dengan toko');
  if (!allowedRoles.includes(profile.role)) {
    throw new HttpError(403, 'Anda tidak memiliki izin untuk aksi ini');
  }

  return { userId: profile.id, role: profile.role, storeId: profile.store_id, adminClient };
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return jsonResponse({ error: 'Method not allowed' }, 405);

  try {
    const caller = await requireCaller(req, ['owner', 'admin', 'kasir']);
    const body = await req.json();

    const conversationId = String(body.conversation_id ?? '').trim();
    const cashierId = String(body.cashier_id ?? caller.userId).trim();
    if (!conversationId) return jsonResponse({ error: 'conversation_id wajib diisi' }, 400);

    if (caller.role === 'kasir' && cashierId !== caller.userId) {
      return jsonResponse({ error: 'Kasir hanya dapat mengambil percakapan untuk dirinya sendiri' }, 403);
    }

    const { data: conv, error: convErr } = await caller.adminClient
      .from('chat_conversations')
      .select('id, store_id, status')
      .eq('id', conversationId)
      .single();

    if (convErr || !conv) return jsonResponse({ error: 'Percakapan tidak ditemukan' }, 404);
    if (conv.store_id !== caller.storeId) {
      return jsonResponse({ error: 'Percakapan bukan milik toko Anda' }, 403);
    }

    const { data: cashierProf, error: cashierErr } = await caller.adminClient
      .from('profiles')
      .select('id, store_id, role, is_active')
      .eq('id', cashierId)
      .single();

    if (cashierErr || !cashierProf || !cashierProf.is_active || cashierProf.store_id !== caller.storeId) {
      return jsonResponse({ error: 'Kasir tujuan tidak valid atau tidak aktif' }, 400);
    }
    if (!['owner', 'admin', 'kasir'].includes(cashierProf.role)) {
      return jsonResponse({ error: 'Pengguna tujuan bukan kasir/admin' }, 400);
    }

    const { data: updated, error: updErr } = await caller.adminClient
      .from('chat_conversations')
      .update({ cashier_id: cashierId })
      .eq('id', conversationId)
      .select()
      .single();

    if (updErr) return jsonResponse({ error: updErr.message }, 500);
    return jsonResponse({ success: true, conversation: updated });
  } catch (err) {
    if (err instanceof HttpError) return jsonResponse({ error: err.message }, err.status);
    return jsonResponse({ error: err instanceof Error ? err.message : 'Internal server error' }, 500);
  }
});
