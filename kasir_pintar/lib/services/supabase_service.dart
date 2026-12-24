import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/supabase_config.dart';

class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError(
        'Layanan server belum siap. Periksa konfigurasi koneksi aplikasi.',
      );
    }
    return Supabase.instance.client;
  }

  static Future<bool> initialize() async {
    if (_initialized) return true;
    if (!SupabaseConfig.isConfigured) {
      return false;
    }

    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        autoRefreshToken: true,
      ),
    );
    _initialized = true;
    return true;
  }
}
