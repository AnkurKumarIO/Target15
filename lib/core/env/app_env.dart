import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Environment configuration reader.
/// Supports both `--dart-define` compile-time values and `.env` via `flutter_dotenv`.
abstract final class AppEnv {
  // Compile-time dart-defines take precedence over dotenv.
  static String get supabaseUrl {
    const fromDefine = String.fromEnvironment('SUPABASE_URL');
    if (fromDefine.isNotEmpty) return fromDefine;
    if (dotenv.isInitialized) {
      return dotenv.env['SUPABASE_URL'] ?? '';
    }
    return '';
  }

  static String get supabaseAnonKey {
    const fromDefine = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (fromDefine.isNotEmpty) return fromDefine;
    if (dotenv.isInitialized) {
      return dotenv.env['SUPABASE_ANON_KEY'] ?? '';
    }
    return '';
  }

  static String get allowedEmailDomain {
    const fromDefine = String.fromEnvironment('ALLOWED_EMAIL_DOMAIN');
    if (fromDefine.isNotEmpty) return fromDefine;
    if (dotenv.isInitialized) {
      return dotenv.env['ALLOWED_EMAIL_DOMAIN'] ?? 'students.vnit.ac.in';
    }
    return 'students.vnit.ac.in';
  }

  /// Load dotenv unless both Supabase values were supplied at compile time.
  static Future<void> init() async {
    const url = String.fromEnvironment('SUPABASE_URL');
    const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (url.isNotEmpty && anonKey.isNotEmpty) return;
    await dotenv.load(fileName: '.env');
  }
}
