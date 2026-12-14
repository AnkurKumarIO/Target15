import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/models/notification_model.dart';

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return NotificationsRepository(supabase);
});

class NotificationsRepository {
  NotificationsRepository(this._supabase);
  final SupabaseClient _supabase;

  Future<NotificationModel?> find(String uid, String id) async {
    final row = await _supabase
        .from('notifications')
        .select()
        .eq('user_id', uid)
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : NotificationModel.fromDatabaseJson(row);
  }

  Future<void> markAsRead(String id) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id)
        .select('id')
        .single();
  }

  Future<void> markIdsAsRead(String uid, Iterable<String> ids) async {
    final idList = ids.toSet().toList();
    if (idList.isEmpty) return;
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', uid)
        .eq('is_read', false)
        .inFilter('id', idList);
  }

  Future<void> markAllAsRead(String uid, DateTime through) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', uid)
        .eq('is_read', false)
        .lte('created_at', through.toUtc().toIso8601String());
  }

  Future<void> deleteIds(String uid, Iterable<String> ids) async {
    final idList = ids.toSet().toList();
    if (idList.isEmpty) return;
    await _supabase
        .from('notifications')
        .delete()
        .eq('user_id', uid)
        .inFilter('id', idList);
  }
}
