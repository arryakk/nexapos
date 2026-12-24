import 'package:flutter_dotenv/flutter_dotenv.dart';

class SupabaseConfig {
  SupabaseConfig._();

  static String _safeEnv(String key) {
    try {
      if (!dotenv.isInitialized) return '';
      return dotenv.maybeGet(key)?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  static String get url {
    const fromDefine = String.fromEnvironment('SUPABASE_URL');
    if (fromDefine.isNotEmpty) return fromDefine;
    return _safeEnv('SUPABASE_URL');
  }

  static String get anonKey {
    const fromDefine = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (fromDefine.isNotEmpty) return fromDefine;
    return _safeEnv('SUPABASE_ANON_KEY');
  }

  static bool get isConfigured =>
      url.startsWith('https://') && anonKey.isNotEmpty;
}
