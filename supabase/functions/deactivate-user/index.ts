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
    const caller = await requireCaller(req, ['owner', 'admin']);
    const body = await req.json();

    const targetUserId = String(body.user_id ?? '').trim();
    const isActive = typeof body.is_active === 'boolean' ? body.is_active : false;

    if (!targetUserId) return jsonResponse({ error: 'user_id wajib diisi' }, 400);
    if (targetUserId === caller.userId) {
      return jsonResponse({ error: 'Tidak dapat menonaktifkan akun sendiri' }, 400);
    }

    const { data: targetProfile, error: targetErr } = await caller.adminClient
      .from('profiles')
      .select('id, role, store_id')
      .eq('id', targetUserId)
      .single();

    if (targetErr || !targetProfile) return jsonResponse({ error: 'Pengguna tidak ditemukan' }, 404);
    if (targetProfile.store_id !== caller.storeId) {
      return jsonResponse({ error: 'Tidak boleh mengubah status pengguna toko lain' }, 403);
    }
    if (targetProfile.role === 'owner') {
      return jsonResponse({ error: 'Owner tidak dapat dinonaktifkan' }, 403);
    }
    if (caller.role !== 'owner' && targetProfile.role === 'admin') {
      return jsonResponse({ error: 'Hanya Owner yang dapat menonaktifkan Admin' }, 403);
    }

    const { error: profErr } = await caller.adminClient
      .from('profiles')
      .update({ is_active: isActive })
      .eq('id', targetUserId);
    if (profErr) return jsonResponse({ error: profErr.message }, 500);

    await caller.adminClient
      .from('staff')
      .update({ is_active: isActive })
      .eq('user_id', targetUserId)
      .eq('store_id', caller.storeId);

    await caller.adminClient
      .from('drivers')
      .update({ is_active: isActive })
      .eq('user_id', targetUserId)
      .eq('store_id', caller.storeId);

    return jsonResponse({ success: true, user_id: targetUserId, is_active: isActive });
  } catch (err) {
    if (err instanceof HttpError) return jsonResponse({ error: err.message }, err.status);
    return jsonResponse({ error: err instanceof Error ? err.message : 'Internal server error' }, 500);
  }
});
