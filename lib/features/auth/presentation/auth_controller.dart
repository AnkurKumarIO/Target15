import 'dart:async';
import '../../notifications/data/review_push.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../roles/presentation/role_provider.dart';
import '../data/auth_repository.dart';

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
}
