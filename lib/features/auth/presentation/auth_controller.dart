import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/auth_repository.dart';
import '../data/role_id_mapper.dart';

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

  // ─── Sign In: Role ID + Password ───
  Future<bool> signInWithRoleId(String id, String password) async {
    state = const AsyncValue.loading();
    try {
      final mappedEmail = RoleIdMapper.toEmail(id);
      await _repository.signInWithPassword(
        email: mappedEmail,
        password: password,
        validateStudentDomain: false,
      );
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  /// Maps role sign-in errors to a safe, generic user-facing message.
  static String roleLoginErrorMessage(Object? error) {
    if (_isNetworkError(error)) {
      return 'Check your connection';
    }
    return 'Invalid ID or password';
  }

  static bool _isNetworkError(Object? error) {
    if (error is AuthRetryableFetchException ||
        error is http.ClientException ||
        error is TimeoutException) {
      return true;
    }
    if (error == null) return false;
    final msg = error.toString().toLowerCase();
    return msg.contains('socketexception') ||
        msg.contains('clientexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('failed to fetch') ||
        msg.contains('connection refused') ||
        msg.contains('connection closed') ||
        msg.contains('network is unreachable') ||
        msg.contains('xmlhttprequest');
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
