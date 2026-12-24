import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/app_exception.dart';
import '../models/profile.dart';
import 'supabase_service.dart';

class AuthService {
  SupabaseClient get _client => SupabaseService.client;

  Session? get currentSession =>
      SupabaseService.isInitialized ? _client.auth.currentSession : null;

  User? get currentUser =>
      SupabaseService.isInitialized ? _client.auth.currentUser : null;

  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  /// Sign in with email and password, then fetch and validate active profile.
  Future<ProfileModel> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailureException('Login gagal. Kredensial tidak valid.');
      }

      return await fetchValidatedProfile(user.id);
    } on AuthException catch (e) {
      throw AuthFailureException(_mapAuthError(e.message), cause: e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AuthFailureException('Gagal login: $e', cause: e);
    }
  }

  /// Register a new Customer account via Supabase Auth.
  Future<ProfileModel?> registerCustomer({
    required String fullName,
    required String email,
    required String password,
    String phone = '',
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'role': 'customer',
          'created_by_admin': false,
        },
      );

      if (response.user == null) {
        throw const AuthFailureException('Pendaftaran gagal. Silakan coba lagi.');
      }

      if (response.session == null) {
        // Email confirmation is enabled on Supabase project
        return null;
      }

      return await fetchValidatedProfile(response.user!.id);
    } on AuthException catch (e) {
      throw AuthFailureException(_mapAuthError(e.message), cause: e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AuthFailureException('Gagal mendaftar: $e', cause: e);
    }
  }

  /// Register a new Store Owner: signs up user (or uses existing session) and creates store via RPC.
  Future<ProfileModel?> registerOwnerWithStore({
    required String ownerName,
    required String email,
    required String password,
    required String storeName,
    required String storeAddress,
    required String phone,
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {
          'full_name': ownerName.trim(),
          'phone': phone.trim(),
          'role': 'customer',
          'created_by_admin': false,
        },
      );

      if (response.user == null) {
        throw const AuthFailureException('Gagal membuat akun Owner.');
      }

      if (response.session == null) {
        // User must confirm email before creating store unless confirmation is disabled
        return null;
      }

      await _client.rpc(
        'register_store_owner',
        params: {
          'p_store_name': storeName.trim(),
          'p_store_address': storeAddress.trim(),
          'p_phone': phone.trim(),
          'p_owner_name': ownerName.trim(),
        },
      );

      return await fetchValidatedProfile(response.user!.id);
    } on AuthException catch (e) {
      throw AuthFailureException(_mapAuthError(e.message), cause: e);
    } on AppException {
      rethrow;
    } catch (e) {
      throw AuthFailureException('Gagal mendaftarkan toko: $e', cause: e);
    }
  }

  /// Upgrade an already-authenticated user without a store into an Owner with a new store.
  Future<ProfileModel> setupStoreForCurrentUser({
    required String ownerName,
    required String storeName,
    required String storeAddress,
    required String phone,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw const AuthFailureException('Sesi tidak ditemukan. Silakan login ulang.');
    }

    await _client.rpc(
      'register_store_owner',
      params: {
        'p_store_name': storeName.trim(),
        'p_store_address': storeAddress.trim(),
        'p_phone': phone.trim(),
        'p_owner_name': ownerName.trim(),
      },
    );

    return fetchValidatedProfile(user.id);
  }

  /// Fetch user profile and enforce `is_active == true`.
  Future<ProfileModel> fetchValidatedProfile(String userId) async {
    final data = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (data == null) {
      await _client.auth.signOut();
      throw const AuthFailureException(
        'Profil akun tidak ditemukan. Hubungi admin toko Anda.',
      );
    }

    final profile = ProfileModel.fromJson(data);
    if (!profile.isActive) {
      await _client.auth.signOut();
      throw const AuthFailureException(
        'Akun Anda sedang dinonaktifkan. Hubungi Owner atau Admin.',
      );
    }

    return profile;
  }

  Future<ProfileModel?> restoreOrRefreshSession() async {
    if (!SupabaseService.isInitialized) return null;
    final session = _client.auth.currentSession;
    if (session == null) return null;

    try {
      if (session.isExpired) {
        final refreshed = await _client.auth.refreshSession();
        if (refreshed.session == null || refreshed.user == null) {
          return null;
        }
        return await fetchValidatedProfile(refreshed.user!.id);
      }
      return await fetchValidatedProfile(session.user.id);
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshSession() async {
    await _client.auth.refreshSession();
  }

  Future<void> resetPassword(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim().toLowerCase());
    } on AuthException catch (e) {
      throw AuthFailureException(_mapAuthError(e.message), cause: e);
    }
  }

  Future<void> signOut() async {
    if (SupabaseService.isInitialized) {
      await _client.auth.signOut();
    }
  }

  String _mapAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email atau password salah.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Silakan cek kotak masuk email Anda.';
    }
    if (lower.contains('user already registered')) {
      return 'Email sudah terdaftar. Silakan login.';
    }
    if (lower.contains('password should be at least')) {
      return 'Password minimal 6 karakter.';
    }
    if (lower.contains('rate limit') || lower.contains('email_send_rate_limit')) {
      return 'Batas pengiriman email tercapai. Silakan tunggu beberapa saat lalu coba kembali.';
    }
    if (lower.contains('network') || lower.contains('socket')) {
      return 'Koneksi internet bermasalah. Periksa jaringan Anda.';
    }
    return raw;
  }
}
