import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/utils/validators.dart';
import '../../roles/presentation/role_provider.dart';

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
