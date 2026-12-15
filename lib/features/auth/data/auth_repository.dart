import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/utils/validators.dart';
import '../../roles/presentation/role_provider.dart';

/// Opens an OAuth authorize URL; injectable so tests can capture the launch.
typedef OAuthUrlLauncher = Future<bool> Function(Uri url);

Future<bool> _launchOAuthUrl(Uri url) async =>
    launchUrl(url, mode: LaunchMode.externalApplication);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AuthRepository(supabase, ref);
});

class AuthRepository {
  AuthRepository(this._supabase, this._ref);

  final SupabaseClient _supabase;
  final Ref _ref;

  User? get currentUser => _supabase.auth.currentUser;

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  // ─── Send magic link ──────────────────────────────────────────────────────
  Future<void> sendMagicLink({required String email, bool createUser = true}) async {
    final err = Validators.validateCollegeEmail(email);
    if (err != null) throw FormatException(err);
    await _supabase.auth.signInWithOtp(
      email: email.trim().toLowerCase(),
      shouldCreateUser: createUser,
      // Match the Android intent filter and Supabase redirect allowlist.
      emailRedirectTo: handlesAndroidAuthLinks ? androidAuthCallback : null,
    );
  }

  // ─── Set password ─────────────────────────────────────────────────────────
  Future<void> setPassword({required String password}) async {
    final err = Validators.validatePassword(password);
    if (err != null) throw FormatException(err);
    await _supabase.auth.updateUser(UserAttributes(password: password));
  }

  // ─── Sign In: College Google (OAuth 2.0 + PKCE) ────────────────────────────
  Future<void> signInWithCollegeGoogle({OAuthUrlLauncher? launch}) async {
    // Web returns to the deployed origin; mobile re-enters via the app scheme
    // allowlisted in Supabase and declared in the Android manifest.
    final redirect = kIsWeb ? Uri.base.origin : androidAuthCallback;
    final res = await _supabase.auth.getOAuthSignInUrl(
      provider: OAuthProvider.google,
      redirectTo: redirect,
    );
    final uri = Uri.tryParse(res.url);
    if (uri == null) {
      throw const FormatException('Google sign-in is unavailable right now.');
    }
    if (kIsWeb) {
      // Same-tab navigation: the PKCE redirect must land in this tab for the
      // SDK's session detection to consume the returned code.
      final opened = await launchUrl(uri, webOnlyWindowName: '_self');
      if (!opened) {
        throw const FormatException(
            "We couldn't open the Google sign-in page.");
      }
      return;
    }
    final opened = await (launch ?? _launchOAuthUrl)(uri);
    if (!opened) {
      throw const FormatException(
          "We couldn't open the Google sign-in page.");
    }
  }

  // ─── Sign In: Email + Password ────────────────────────────────────────────
  Future<AuthResponse?> signInWithPassword({
    required String email,
    required String password,
    bool validateStudentDomain = true,
  }) async {
    if (validateStudentDomain) {
      final err = Validators.validateCollegeEmail(email);
      if (err != null) throw FormatException(err);
    }
    return await _supabase.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  // ─── Password state ───────────────────────────────────────────────────────
  bool get hasPassword {
    final user = currentUser;
    if (user == null) return false;
    return user.userMetadata?['has_password'] == true;
  }

  Future<void> markPasswordSet() async {
    await _supabase.auth.updateUser(
      UserAttributes(data: {'has_password': true}),
    );
  }

  // ─── Sign Out ─────────────────────────────────────────────────────────────
  Future<void> signOut() async {
    _ref.read(studentViewModeProvider.notifier).state = false;
    _ref.read(clubHeadViewModeProvider.notifier).state = false;
    await _supabase.auth.signOut();
  }
}
