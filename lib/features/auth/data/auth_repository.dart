import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/utils/validators.dart';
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

  void devLogin() {
    _ref.read(devModeProvider.notifier).loginAsDev();
  }

  // ─── Sign Up Flow (Step 1): Send OTP to verify email ───
  /// Sends an OTP to the user's college email for first-time registration.
  Future<void> sendSignUpOtp({required String email}) async {
    final validationError = Validators.validateCollegeEmail(email);
    if (validationError != null) {
      throw FormatException(validationError);
    }

    await _supabase.auth.signInWithOtp(
      email: email.trim().toLowerCase(),
      shouldCreateUser: true,
    );
  }

  // ─── Password Reset Flow: Send OTP to reset password ───
  /// Sends an OTP to the user's registered college email for password reset.
  Future<void> sendPasswordResetOtp({required String email}) async {
    final validationError = Validators.validateCollegeEmail(email);
    if (validationError != null) {
      throw FormatException(validationError);
    }

    await _supabase.auth.signInWithOtp(
      email: email.trim().toLowerCase(),
      shouldCreateUser: false,
    );
  }

  // ─── Sign Up Flow (Step 2): Verify OTP ───
  /// Verifies the 6-digit OTP. After this, user is authenticated.
  Future<AuthResponse> verifyOtp({
    required String email,
    required String token,
  }) async {
    final validationError = Validators.validateOtp(token);
    if (validationError != null) {
      throw FormatException(validationError);
    }

    return await _supabase.auth.verifyOTP(
      email: email.trim().toLowerCase(),
      token: token.trim(),
      type: OtpType.email,
    );
  }

  // ─── Sign Up Flow (Step 3): Set password after OTP verification ───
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
    if (validateStudentDomain &&
        email.trim().toLowerCase() == devUserEmail.toLowerCase() &&
        password == devUserPassword) {
      devLogin();
      return null;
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
      _ref.read(devModeProvider.notifier).logout();
    }
    await _supabase.auth.signOut();
  }
}
