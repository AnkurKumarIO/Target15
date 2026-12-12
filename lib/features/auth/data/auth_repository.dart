import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/utils/validators.dart';
import '../../roles/presentation/role_provider.dart';
import 'dev_auth_provider.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AuthRepository(supabase, ref);
});

class AuthRepository {
  AuthRepository(this._supabase, this._ref);

  final SupabaseClient _supabase;
  final Ref _ref;

  User? get currentUser {
    if (_ref.read(devModeProvider)) {
      return devUser;
    }
    return _supabase.auth.currentUser;
  }

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  void devLogin({DevPreviewRole role = DevPreviewRole.student}) {
    _ref.read(studentViewModeProvider.notifier).state = false;
    _ref.read(clubHeadViewModeProvider.notifier).state =
        role == DevPreviewRole.clubHead;
    _ref.read(devRoleProvider.notifier).setRole(role);
    _ref.read(devModeProvider.notifier).loginAsDev();
  }

  // ─── Sign Up / Sign In: Send magic link ───
  /// Sends a magic link to the user's college email.
  /// For new users (shouldCreateUser: true) this registers them;
  /// for existing users it signs them in. Supabase handles both via the same link.
  Future<void> sendMagicLink({required String email, bool createUser = true}) async {
    final validationError = Validators.validateCollegeEmail(email);
    if (validationError != null) {
      throw FormatException(validationError);
    }

    await _supabase.auth.signInWithOtp(
      email: email.trim().toLowerCase(),
      shouldCreateUser: createUser,
    );
  }

  // ─── Set password after magic link sign-in ───
  /// Sets a password for the currently authenticated user.
  /// Call this after OTP verification to enable password-based login.
  Future<void> setPassword({required String password}) async {
    if (_ref.read(devModeProvider)) {
      return;
    }

    final validationError = Validators.validatePassword(password);
    if (validationError != null) {
      throw FormatException(validationError);
    }

    await _supabase.auth.updateUser(
      UserAttributes(password: password),
    );
  }

  // ─── Sign In Flow: Email + Password ───
  /// Signs in a returning user with email and password.
  /// When [validateStudentDomain] is true (default), enforces student/VNIT
  /// email domain rules and dev-bypass credentials.
  Future<AuthResponse?> signInWithPassword({
    required String email,
    required String password,
    bool validateStudentDomain = true,
  }) async {
    // Check if dev credentials were used (Student sign-in only)
    if (validateStudentDomain) {
      final cleanEmail = email.trim().toLowerCase();
      if (cleanEmail == devUserEmail.toLowerCase() &&
          password == devUserPassword) {
        devLogin(role: DevPreviewRole.student);
        return null;
      }
      if (cleanEmail == devCrEmail.toLowerCase() &&
          password == devCrPassword) {
        devLogin(role: DevPreviewRole.cr);
        return null;
      }
      if (cleanEmail == devSportsSecEmail.toLowerCase() &&
          password == devSportsSecPassword) {
        devLogin(role: DevPreviewRole.sportsSecretary);
        return null;
      }
    }

    if (validateStudentDomain) {
      final validationError = Validators.validateCollegeEmail(email);
      if (validationError != null) {
        throw FormatException(validationError);
      }
    }

    return await _supabase.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  // ─── Check if user has set a password ───
  /// Users who signed up via OTP but haven't set a password yet will have
  /// identities without a password factor. We store a flag in user_metadata.
  bool get hasPassword {
    if (_ref.read(devModeProvider)) {
      return true;
    }
    final user = currentUser;
    if (user == null) return false;
    return user.userMetadata?['has_password'] == true;
  }

  /// Mark that the user has set their password in metadata.
  Future<void> markPasswordSet() async {
    if (_ref.read(devModeProvider)) return;

    await _supabase.auth.updateUser(
      UserAttributes(data: {'has_password': true}),
    );
  }

  // ─── Sign Out ───
  Future<void> signOut() async {
    if (_ref.read(devModeProvider)) {
      _ref.read(devRoleProvider.notifier).setRole(DevPreviewRole.student);
      _ref.read(devModeProvider.notifier).logout();
    }
    _ref.read(studentViewModeProvider.notifier).state = false;
    _ref.read(clubHeadViewModeProvider.notifier).state = false;
    await _supabase.auth.signOut();
  }
}
