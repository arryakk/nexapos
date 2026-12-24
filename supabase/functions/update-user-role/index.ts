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

const VALID_ROLES = ['admin', 'kasir', 'driver', 'pj'] as const;

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return jsonResponse({ error: 'Method not allowed' }, 405);

  try {
    const caller = await requireCaller(req, ['owner', 'admin']);
    const body = await req.json();

    const targetUserId = String(body.user_id ?? '').trim();
    const newRole = String(body.role ?? '').trim().toLowerCase();
    const newRoles: string[] | undefined = Array.isArray(body.roles)
      ? body.roles
          .map((r: unknown) => String(r).trim().toLowerCase())
          .filter((r: string) => (VALID_ROLES as readonly string[]).includes(r))
      : undefined;

    if (!targetUserId) return jsonResponse({ error: 'user_id wajib diisi' }, 400);
    if (!VALID_ROLES.includes(newRole as typeof VALID_ROLES[number])) {
      return jsonResponse({ error: 'Role tidak valid' }, 400);
    }

    const { data: targetProfile, error: targetErr } = await caller.adminClient
      .from('profiles')
      .select('id, role, store_id, full_name, phone')
      .eq('id', targetUserId)
      .single();

    if (targetErr || !targetProfile) return jsonResponse({ error: 'Pengguna tidak ditemukan' }, 404);
    if (targetProfile.store_id !== caller.storeId) {
      return jsonResponse({ error: 'Tidak boleh mengubah pengguna toko lain' }, 403);
    }
    if (targetProfile.role === 'owner') {
      return jsonResponse({ error: 'Role Owner tidak dapat diubah melalui fungsi ini' }, 403);
    }
    if (caller.role !== 'owner' && (targetProfile.role === 'admin' || newRole === 'admin')) {
      return jsonResponse({ error: 'Hanya Owner yang dapat mengelola role Admin' }, 403);
    }

    const { error: updProfErr } = await caller.adminClient
      .from('profiles')
      .update({ role: newRole })
      .eq('id', targetUserId);
    if (updProfErr) return jsonResponse({ error: updProfErr.message }, 500);

    const finalRoles = newRoles && newRoles.length > 0 ? newRoles : [newRole];
    await caller.adminClient
      .from('staff')
      .update({ position: newRole, roles: finalRoles })
      .eq('user_id', targetUserId)
      .eq('store_id', caller.storeId);

    const isDriver = finalRoles.includes('driver') || newRole === 'driver';
    const { data: existingDriver } = await caller.adminClient
      .from('drivers')
      .select('id')
      .eq('user_id', targetUserId)
      .eq('store_id', caller.storeId)
      .maybeSingle();

    if (isDriver && !existingDriver) {
      await caller.adminClient.from('drivers').insert({
        user_id: targetUserId,
        store_id: caller.storeId,
        driver_name: targetProfile.full_name,
        phone: targetProfile.phone ?? '',
        is_active: true,
      });
    } else if (existingDriver) {
      await caller.adminClient
        .from('drivers')
        .update({ is_active: isDriver })
        .eq('id', existingDriver.id);
    }

    return jsonResponse({ success: true, user_id: targetUserId, role: newRole, roles: finalRoles });
  } catch (err) {
    if (err instanceof HttpError) return jsonResponse({ error: err.message }, err.status);
    return jsonResponse({ error: err instanceof Error ? err.message : 'Internal server error' }, 500);
  }
});
