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

const VALID_STAFF_ROLES = ['admin', 'kasir', 'driver', 'pj'] as const;

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return jsonResponse({ error: 'Method not allowed' }, 405);

  try {
    const caller = await requireCaller(req, ['owner', 'admin']);
    const body = await req.json();

    const email = String(body.email ?? '').trim().toLowerCase();
    const password = String(body.password ?? '');
    const fullName = String(body.full_name ?? '').trim();
    const phone = String(body.phone ?? '').trim();
    const requestedRole = String(body.role ?? 'kasir').trim().toLowerCase();
    const storeId = String(body.store_id ?? caller.storeId).trim();
    const rolesArray: string[] = Array.isArray(body.roles) && body.roles.length > 0
      ? body.roles
          .map((r: unknown) => String(r).trim().toLowerCase())
          .filter((r: string) => (VALID_STAFF_ROLES as readonly string[]).includes(r))
      : [requestedRole];

    if (!email || !email.includes('@')) return jsonResponse({ error: 'Email tidak valid' }, 400);
    if (password.length < 6) return jsonResponse({ error: 'Password minimal 6 karakter' }, 400);
    if (!fullName) return jsonResponse({ error: 'Nama lengkap wajib diisi' }, 400);
    if (!VALID_STAFF_ROLES.includes(requestedRole as typeof VALID_STAFF_ROLES[number])) {
      return jsonResponse({ error: 'Role staff tidak valid' }, 400);
    }
    if (caller.role !== 'owner' && requestedRole === 'admin') {
      return jsonResponse({ error: 'Hanya Owner yang dapat membuat akun Admin' }, 403);
    }
    if (storeId !== caller.storeId) {
      return jsonResponse({ error: 'Tidak dapat membuat staff untuk toko lain' }, 403);
    }
    if (rolesArray.length === 0) rolesArray.push(requestedRole);

    const { data: createdAuth, error: authErr } = await caller.adminClient.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: {
        full_name: fullName,
        phone,
        role: requestedRole,
        store_id: storeId,
        created_by_admin: true,
      },
    });

    if (authErr || !createdAuth?.user) {
      return jsonResponse({ error: authErr?.message ?? 'Gagal membuat akun Auth staff' }, 400);
    }

    const newUserId = createdAuth.user.id;
    const { error: profileErr } = await caller.adminClient.from('profiles').upsert(
      {
        id: newUserId,
        email,
        full_name: fullName,
        phone,
        role: requestedRole,
        store_id: storeId,
        is_active: true,
      },
      { onConflict: 'id' },
    );

    if (profileErr) {
      await caller.adminClient.auth.admin.deleteUser(newUserId);
      return jsonResponse({ error: 'Gagal menyimpan profil staff: ' + profileErr.message }, 500);
    }

    const { data: staffRow, error: staffErr } = await caller.adminClient
      .from('staff')
      .insert({
        user_id: newUserId,
        store_id: storeId,
        employee_name: fullName,
        phone,
        position: requestedRole,
        roles: rolesArray,
        is_active: true,
      })
      .select()
      .single();

    if (staffErr) {
      await caller.adminClient.from('profiles').delete().eq('id', newUserId);
      await caller.adminClient.auth.admin.deleteUser(newUserId);
      return jsonResponse({ error: 'Gagal menyimpan data staff: ' + staffErr.message }, 500);
    }

    if (rolesArray.includes('driver') || requestedRole === 'driver') {
      await caller.adminClient.from('drivers').insert({
        user_id: newUserId,
        store_id: storeId,
        driver_name: fullName,
        phone,
        is_active: true,
      });
    }

    return jsonResponse({ success: true, user_id: newUserId, staff: staffRow }, 201);
  } catch (err) {
    if (err instanceof HttpError) return jsonResponse({ error: err.message }, err.status);
    return jsonResponse({ error: err instanceof Error ? err.message : 'Internal server error' }, 500);
  }
});
