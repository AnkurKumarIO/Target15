import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/models/notification_model.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return NotificationsRepository(supabase);
});

class NotificationsRepository {
  NotificationsRepository(this._supabase);
  final SupabaseClient _supabase;

  Future<List<NotificationModel>> getNotifications(String userId) async {
    try {
      final response = await _supabase
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      final list = (response as List<dynamic>)
          .map((item) => NotificationModel.fromDatabaseJson(item as Map<String, dynamic>))
          .toList();

      return list;
    } catch (_) {
      // If table is not yet provisioned on cloud or in offline testing, fallback to sample data
      return sampleNotifications;
    }
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId);
    } catch (_) {}
  }

  Future<void> markAllAsRead(String userId) async {
    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId);
    } catch (_) {}
  }
}

