import '../../communities/data/academic_cache.dart';
import 'package:flutter/painting.dart' show PaintingBinding;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../roles/presentation/role_provider.dart';
import 'google_sign_in.dart';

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

  // ─── Sign In: College Google (OAuth 2.0 + PKCE) ────────────────────────────
  Future<void> signInWithCollegeGoogle({OAuthUrlLauncher? launch}) async {
    final redirect = kIsWeb ? Uri.base.origin : mobileAuthCallback;
    final res = await _supabase.auth.getOAuthSignInUrl(
      provider: OAuthProvider.google,
      redirectTo: redirect,
      queryParams: const {'prompt': 'select_account'},
    );
    final uri = Uri.tryParse(res.url);
    if (uri == null ||
        !uri.hasAuthority ||
        !{'https', 'http'}.contains(uri.scheme)) {
      throw const GoogleLaunchFailure();
    }
    if (handlesMobileAuthLinks) await GoogleSignIn.markStarted();
    try {
      final opened = kIsWeb
          ? await launchUrl(uri, webOnlyWindowName: '_self')
          : await (launch ?? _launchOAuthUrl)(uri);
      if (!opened) throw const GoogleLaunchFailure();
    } catch (_) {
      if (handlesMobileAuthLinks) await GoogleSignIn.takePending();
      throw const GoogleLaunchFailure();
    }
  }

  // ─── Sign Out ─────────────────────────────────────────────────────────────
  Future<void> signOut() async {
    _ref.read(studentViewModeProvider.notifier).state = false;
    _ref.read(clubHeadViewModeProvider.notifier).state = false;
    await _supabase.auth.signOut();
    await AcademicCache.clear();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }
}
