import { createClient, SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';

export interface CallerContext {
  userId: string;
  role: string;
  storeId: string;
  isActive: boolean;
  adminClient: SupabaseClient;
}

export async function requireAuthenticatedCaller(
  req: Request,
  allowedRoles: string[],
): Promise<CallerContext> {
  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');

  if (!supabaseUrl || !serviceRoleKey) {
    throw new Error('Server misconfiguration: missing Supabase environment secrets');
  }

  const authHeader = req.headers.get('Authorization') ?? '';
  const token = authHeader.replace(/^Bearer\s+/i, '').trim();
  if (!token) {
    throw new HttpError(401, 'Missing Authorization bearer token');
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: userData, error: userErr } = await adminClient.auth.getUser(token);
  if (userErr || !userData?.user) {
    throw new HttpError(401, 'Invalid or expired session token');
  }

  const { data: profile, error: profErr } = await adminClient
    .from('profiles')
    .select('id, role, store_id, is_active')
    .eq('id', userData.user.id)
    .single();

  if (profErr || !profile) {
    throw new HttpError(403, 'Caller profile not found');
  }

  if (!profile.is_active) {
    throw new HttpError(403, 'Akun pemanggil tidak aktif');
  }

  if (!profile.store_id) {
    throw new HttpError(403, 'Pemanggil belum terhubung dengan toko');
  }

  if (!allowedRoles.includes(profile.role)) {
    throw new HttpError(403, 'Anda tidak memiliki izin untuk aksi ini');
  }

  return {
    userId: profile.id,
    role: profile.role,
    storeId: profile.store_id,
    isActive: profile.is_active,
    adminClient,
  };
}

export class HttpError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}
