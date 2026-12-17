import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../domain/group_post_model.dart';

abstract final class AcademicCache {
  static const storage = FlutterSecureStorage();
  static const channels = ['class', 'department', 'tnp'];
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  static String key(String channel) => 'buddy.recent.$channel';
  static Future<void> _tail = Future.value();
  static Future<void> _queue(Future<void> Function() action) {
    _tail = _tail.then((_) => action()).catchError((Object _) {});
    return _tail;
  }

  static Future<void> clear() async {
    if (!supported) return;
    await _queue(() async {
      for (final scope in channels) {
        try {
          await storage.delete(key: key(scope));
        } catch (_) {}
      }
    });
  }

  static Future<void> save(
      String uid, String channel, String scope, List<GroupPostModel> posts) {
    if (!supported) return Future.value();
    final payload = jsonEncode({
      'owner': uid,
      'scope': scope,
      'saved': DateTime.now().toUtc().toIso8601String(),
      'items': [
        for (final p in posts.take(20))
          {
            'title': p.title,
            'body': p.body,
            'date': p.createdAt.toUtc().toIso8601String()
          }
      ]
    });
    return _queue(() => storage.write(key: key(channel), value: payload));
  }

  static List<Map<String, dynamic>> decode(
      String value, String uid, String scope, DateTime now) {
    final obj = jsonDecode(value) as Map<String, dynamic>;
    if (obj['owner'] != uid || obj['scope'] != scope) return [];
    final age = now.difference(DateTime.parse(obj['saved'] as String));
    if (age.isNegative || age >= const Duration(hours: 24)) return [];
    return (obj['items'] as List).cast<Map<String, dynamic>>();
  }

  // A cold offline start has no profile. Only recover the last saved
  // scope for this account, never use the snapshot to authorize requests.
  static Future<List<Map<String, dynamic>>> recover(
      String uid, String channel, String? knownScope) async {
    if (!supported || uid.isEmpty || !channels.contains(channel)) return [];
    await _tail;
    final data = await storage.read(key: key(channel));
    if (data == null) return [];
    final scope = knownScope ?? jsonDecode(data)['scope'];
    if (scope is! String || scope.isEmpty) return [];
    return decode(data, uid, scope, DateTime.now());
  }

  static Future<List<Map<String, dynamic>>> read(
      String uid, String channel, String scope) async {
    await _tail;
    final data = await storage.read(key: key(channel));
    return data == null ? [] : decode(data, uid, scope, DateTime.now());
  }
}
