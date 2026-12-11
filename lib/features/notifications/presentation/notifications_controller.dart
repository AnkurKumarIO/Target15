import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/models/notification_model.dart';
import '../data/notifications_repository.dart';

/// Streams notifications in real-time.
/// Emits a new list whenever a notification is inserted, updated or deleted
/// for the current user — badge count updates instantly.
final notificationsControllerProvider =
    StreamProvider<List<NotificationModel>>((ref) {
  final isDev  = ref.watch(devModeProvider);
  final user   = ref.watch(currentUserProvider);
  final supabase = ref.watch(supabaseClientProvider);

  if (isDev) {
    return Stream.value(List.of(sampleNotifications));
  }

  if (user == null) return Stream.value([]);

  // Supabase Realtime stream — fires on every INSERT/UPDATE/DELETE
  return supabase
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .order('created_at', ascending: false)
      .map((rows) => rows
          .map((r) => NotificationModel.fromDatabaseJson(r))
          .toList());
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final state = ref.watch(notificationsControllerProvider);
  return state.maybeWhen(
    data: (notifications) => notifications.where((n) => !n.isRead).length,
    orElse: () => 0,
  );
});

// Keep a notifier for mark-as-read actions (write-only, doesn't affect stream)
final notificationsActionsProvider =
    Provider<NotificationsRepository>((ref) {
  return ref.watch(notificationsRepositoryProvider);
});

