import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/utils/validators.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AuthRepository(supabase);
});

class AuthRepository {
  AuthRepository(this._supabase);

  final SupabaseClient _supabase;

  User? get currentUser => _supabase.auth.currentUser;

  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  /// Send OTP to user's college email
  Future<void> sendOtp({required String email}) async {
    final validationError = Validators.validateCollegeEmail(email);
    if (validationError != null) {
      throw FormatException(validationError);
    }

    await _supabase.auth.signInWithOtp(
      email: email.trim().toLowerCase(),
      shouldCreateUser: true,
    );
  }

  /// Verify 6-digit email OTP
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

  /// Sign out current user
  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}
