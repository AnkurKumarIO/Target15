import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/models/notification_model.dart';
import '../data/notifications_repository.dart';

/// Streams notifications in real-time for the current user.
final notificationsControllerProvider =
    StreamProvider<List<NotificationModel>>((ref) {
  final user = ref.watch(currentUserProvider);
  final supabase = ref.watch(supabaseClientProvider);

  if (user == null) return Stream.value([]);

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

final notificationsActionsProvider =
    Provider<NotificationsRepository>((ref) {
  return ref.watch(notificationsRepositoryProvider);
});
