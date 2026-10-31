import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/auth_repository.dart';

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<void>>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  return AuthController(repo);
});

class AuthController extends StateNotifier<AsyncValue<void>> {
  AuthController(this._repository) : super(const AsyncValue.data(null));

  final AuthRepository _repository;

  // ─── Dev Login ───
  Future<bool> devLogin() async {
    state = const AsyncValue.loading();
    try {
      _repository.devLogin();
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  // ─── Sign Up: Send OTP ───
  Future<bool> sendSignUpOtp(String email) async {
    state = const AsyncValue.loading();
    try {
      await _repository.sendSignUpOtp(email: email);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  // ─── Forgot Password: Send Reset OTP ───
  Future<bool> sendPasswordResetOtp(String email) async {
    state = const AsyncValue.loading();
    try {
      await _repository.sendPasswordResetOtp(email: email);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  // ─── Sign Up: Verify OTP ───
  Future<bool> verifyOtp(String email, String token) async {
    state = const AsyncValue.loading();
    try {
      await _repository.verifyOtp(email: email, token: token);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  // ─── Sign Up: Create password ───
  Future<bool> createPassword(String password) async {
    state = const AsyncValue.loading();
    try {
      await _repository.setPassword(password: password);
      await _repository.markPasswordSet();
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  // ─── Sign In: Email + Password ───
  Future<bool> signInWithPassword(String email, String password) async {
    state = const AsyncValue.loading();
    try {
      await _repository.signInWithPassword(email: email, password: password);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  // ─── Sign Out ───
  Future<void> signOut() async {
    state = const AsyncValue.loading();
    try {
      await _repository.signOut();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Whether the current user has already set a password.
  bool get hasPassword => _repository.hasPassword;
}
