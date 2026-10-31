import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/models/notification_model.dart';
import '../data/notifications_repository.dart';

final notificationsControllerProvider =
    StateNotifierProvider<NotificationsController, AsyncValue<List<NotificationModel>>>((ref) {
  final repo = ref.watch(notificationsRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final isDev = ref.watch(devModeProvider);
  return NotificationsController(repo, user?.id ?? 'dev-user-001', isDev);
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final state = ref.watch(notificationsControllerProvider);
  return state.maybeWhen(
    data: (notifications) => notifications.where((n) => !n.isRead).length,
    orElse: () => 0,
  );
});

class NotificationsController extends StateNotifier<AsyncValue<List<NotificationModel>>> {
  NotificationsController(this._repository, this._userId, this._isDev)
      : super(const AsyncValue.loading()) {
    load();
  }

  final NotificationsRepository _repository;
  final String _userId;
  final bool _isDev;

  Future<void> load() async {
    try {
      if (_isDev) {
        state = AsyncValue.data(List.of(sampleNotifications));
        return;
      }
      final items = await _repository.getNotifications(_userId);
      state = AsyncValue.data(items);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> markAsRead(String notificationId) async {
    final current = state.value;
    if (current == null) return;

    final updated = current.map((n) {
      if (n.id == notificationId) {
        return n.copyWith(isRead: true);
      }
      return n;
    }).toList();

    state = AsyncValue.data(updated);

    if (!_isDev) {
      await _repository.markAsRead(notificationId);
    }
  }

  Future<void> markAllAsRead() async {
    final current = state.value;
    if (current == null) return;

    final updated = current.map((n) => n.copyWith(isRead: true)).toList();
    state = AsyncValue.data(updated);

    if (!_isDev) {
      await _repository.markAllAsRead(_userId);
    }
  }
}

