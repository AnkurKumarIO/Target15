import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'feed_provider.dart';
import '../models/notification_model.dart';

final notificationProvider = Provider<List<NotificationModel>>(
  (ref) => ref.watch(feedProvider).notifications,
);

final unreadNotificationCountProvider = Provider<int>((ref) {
  return ref.watch(notificationProvider).where((item) => !item.isRead).length;
});