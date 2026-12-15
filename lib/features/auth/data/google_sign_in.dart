import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/env/app_env.dart';
import '../../../core/errors/app_error_handler.dart';

// Only store the app-owned message, not the incoming browser URL.
final webAuthNoticeProvider = StateProvider<String?>((_) => null);

class GoogleLaunchFailure implements Exception {
  const GoogleLaunchFailure();
}

/// This marker only selects callback copy after a browser round trip, including
/// when Android has reclaimed the app. It never determines the signed-in user.
abstract final class GoogleSignIn {
  static const _key = 'googleSignInStartedAt';
  static const launchFailure =
      'We couldn’t open Google sign-in. Try again or sign in with your email.';
  static String get collegeAccounts =>
      'Use your official @${AppEnv.allowedEmailDomain} or @vnit.ac.in Google account.';
  static String get failed => 'Google sign-in didn’t finish. $collegeAccounts';

  // Supabase keeps the first sign-up method in provider. An existing email
  // account that later connects Google lists it in providers instead.
  static bool hasGoogleIdentity(User? user) {
    final metadata = user?.appMetadata;
    final providers = metadata?['providers'];
    return metadata?['provider'] == 'google' ||
        (providers is List && providers.contains('google'));
  }

  static bool collegeEmail(String? email) {
    final parts = email?.trim().toLowerCase().split('@');
    return parts != null &&
        parts.length == 2 &&
        parts.first.isNotEmpty &&
        (parts.last == AppEnv.allowedEmailDomain.toLowerCase() ||
            parts.last == 'vnit.ac.in');
  }

  static Future<void> markStarted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<bool> takePending() async {
    final prefs = await SharedPreferences.getInstance();
    final start = prefs.getInt(_key);
    if (start == null) return false;
    await prefs.remove(_key);
    final elapsed = DateTime.now().millisecondsSinceEpoch - start;
    return elapsed >= 0 && elapsed < const Duration(minutes: 30).inMilliseconds;
  }

  static Map<String, String> callbackParams(Uri uri) {
    final fragment = uri.fragment;
    final params = <String, String>{...uri.queryParameters};
    if (fragment.contains('=')) {
      try {
        params.addAll(Uri.splitQueryString(
            fragment.substring(fragment.indexOf('?') + 1)));
      } on FormatException {
        params['error'] = 'invalid_response';
      }
    }
    return params;
  }

  static bool hasError(Map<String, String> params) =>
      ['error', 'error_code', 'error_description'].any(params.containsKey);

  static String? webNotice(Uri uri) {
    final params = callbackParams(uri);
    if (hasError(params)) return callbackError(params);
    // Only shown when SDK initialization ends back at the login screen.
    if (params.containsKey('code')) {
      return 'Sign-in didn’t finish. Please try again.';
    }
    return null;
  }

  // A denied consent prompt is a normal return to the login screen.
  static String? callbackError(Map<String, String> params) {
    final code = params['error_code'] ?? params['error'];
    final reason = (params['error_description'] ?? '').toLowerCase();
    if (reason.contains('domain') ||
        reason.contains('official college') ||
        code == 'email_address_not_authorized') {
      return collegeAccounts;
    }
    if ((params['error'] == 'access_denied' && code == 'provider_error') ||
        code == 'access_denied' ||
        code == 'user_cancelled' ||
        reason.contains('user denied access') ||
        reason.contains('user canceled')) {
      return null;
    }
    return failed;
  }

  static String failure(Object? error) {
    if (error is GoogleLaunchFailure) return launchFailure;
    if (error is AuthException &&
        error.code == 'email_address_not_authorized') {
      return collegeAccounts;
    }
    return AppErrorHandler.message(error, failed);
  }
}
