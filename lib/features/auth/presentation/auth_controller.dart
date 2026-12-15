import 'dart:async';
import '../../notifications/data/review_push.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../roles/presentation/role_provider.dart';
import '../data/auth_repository.dart';
import '../data/role_id_mapper.dart';

final signOutRequestedProvider = StateProvider<bool>((_) => false);

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<void>>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  return AuthController(repo, ref);
});

class AuthController extends StateNotifier<AsyncValue<void>> {
  AuthController(this._repository, this._ref)
      : super(const AsyncValue.data(null));

  final AuthRepository _repository;
  final Ref _ref;

  // ─── Send magic link (sign up or sign in) ───
  Future<bool> sendMagicLink(String email, {bool createUser = true}) async {
    state = const AsyncValue.loading();
    try {
      await _repository.sendMagicLink(email: email, createUser: createUser);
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

  // ─── Sign In: College Google (OAuth) ───
  Future<bool> signInWithCollegeGoogle() async {
    state = const AsyncValue.loading();
    try {
      await _repository.signInWithCollegeGoogle();
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  /// Maps College Google sign-in errors to safe, user-facing messages. The
  /// backend still rejects non-institutional emails at user creation, so a
  /// failed exchange surfaces here as a domain-rule message.
  static String googleLoginErrorMessage(Object? error) {
    if (_isNetworkError(error)) {
      return 'Check your connection';
    }
    return 'Only @students.vnit.ac.in Google accounts can sign in. '
        'Try your college email or use the email-link sign-in.';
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
      final push = _ref.read(reviewPushProvider);
      if (push.enabled) {
        await push
            .sync(optIn: false)
            .timeout(const Duration(seconds: 6), onTimeout: () {});
      }
      _ref.read(signOutRequestedProvider.notifier).state = true;
      await _repository.signOut();
      _ref.read(studentViewModeProvider.notifier).state = false;
      _ref.read(clubHeadViewModeProvider.notifier).state = false;
      state = const AsyncValue.data(null);
    } catch (e, st) {
      _ref.read(signOutRequestedProvider.notifier).state = false;
      state = AsyncValue.error(e, st);
    }
  }

  /// Whether the current user has already set a password.
  bool get hasPassword => _repository.hasPassword;
}
