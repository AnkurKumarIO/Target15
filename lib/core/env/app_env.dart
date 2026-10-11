import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Environment configuration reader.
/// Supports both `--dart-define` compile-time values and `.env` via `flutter_dotenv`.
abstract final class AppEnv {
  // Compile-time dart-defines take precedence, followed by dotenv, followed by safe fallbacks.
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

  /// Initialize dotenv safely (does not crash if file is missing in tests)
  static Future<void> init() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // In test environments or when using --dart-define exclusively, .env is optional.
    }
  }
}
