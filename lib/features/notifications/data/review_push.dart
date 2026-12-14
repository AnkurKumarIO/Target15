import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/supabase/supabase_client.dart';

final reviewPushProvider = ChangeNotifierProvider<ReviewPush>((ref) {
  return ReviewPush(() => ref.read(supabaseClientProvider));
});

class ReviewPush extends ChangeNotifier {
  ReviewPush(this._client);
  final SupabaseClient Function() _client;
  SupabaseClient get _db => _client();
  static const _owner = 'reviews.owner';
  static const _token = 'reviews.token';
  static const _inboxOwner = 'inbox.owner';
  static const _pendingSetup = 'inbox.pendingSetup';
  bool inboxEnabled = false;

  // The setup sheet can be accepted before Firebase or login is ready.
  Future<void> allowFromSetup() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_pendingSetup, true);
    await sync();
  }

  bool enabled = false;
  bool available = false;
  bool busy = false;
  String? error;
  StreamSubscription<String>? _refresh;
  Future<void> _tail = Future.value();
  bool _disposed = false;

  Future<void> initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Firebase.initializeApp();
      if (_disposed) return;
      available = true;
      // The worker sends to FCM tokens. onRegistered returns an installation ID.
      // ignore: deprecated_member_use
      _refresh = FirebaseMessaging.instance.onTokenRefresh.listen(
        (_) => sync(),
        onError: (Object _) => _failed(),
      );
      await sync();
    } catch (_) {
      debugPrint('Android push unavailable. Continuing with the inbox.');
    }
  }

  void _failed() {
    error = 'Could not sync phone alerts. Try again.';
    if (!_disposed) notifyListeners();
  }

  Future<void> sync({bool? optIn}) {
    if (!available || _disposed) return Future.value();
    final uid = _db.auth.currentUser?.id;
    _tail = _tail.then((_) async {
      if (_disposed || uid != _db.auth.currentUser?.id) return;
      busy = true;
      error = null;
      notifyListeners();
      try {
        final prefs = await SharedPreferences.getInstance();
        final setup = prefs.getBool(_pendingSetup) == true;
        final owner = prefs.getString(_owner);
        final previous = prefs.getString(_token);
        final messaging = FirebaseMessaging.instance;
        enabled = uid != null && owner == uid;
        inboxEnabled = enabled && prefs.getString(_inboxOwner) == uid;
        if (optIn == false || (owner != null && owner != uid)) {
          if (previous != null && enabled) {
            await _db.rpc<void>('unbind_review_push', params: {
              'p_token': previous
            }).timeout(const Duration(seconds: 5));
          }
          await messaging.setAutoInitEnabled(false);
          // ignore: deprecated_member_use
          await messaging.deleteToken();
          await prefs.remove(_pendingSetup);
          await prefs.remove(_inboxOwner);
          inboxEnabled = false;
          await prefs.remove(_owner);
          await prefs.remove(_token);
          enabled = false;
          return;
        }
        if (uid == null || (!enabled && optIn != true && !setup)) return;
        final settings = optIn == true
            ? await messaging.requestPermission()
            : await messaging.getNotificationSettings();
        if (settings.authorizationStatus != AuthorizationStatus.authorized) {
          error = 'Allow notifications in Android settings to receive alerts.';
          return;
        }
        // ignore: deprecated_member_use
        final token = await messaging.getToken();
        if (token == null || _db.auth.currentUser?.id != uid) return;
        final allAlerts = optIn == true || inboxEnabled || setup;
        await _db.rpc<void>(allAlerts ? 'bind_inbox_push' : 'bind_review_push',
            params: {
              'p_token': token,
              'p_previous': previous
            }).timeout(const Duration(seconds: 8));
        await prefs.setString(_owner, uid);
        await prefs.setString(_token, token);
        if (allAlerts) await prefs.setString(_inboxOwner, uid);
        if (setup) await prefs.remove(_pendingSetup);
        inboxEnabled = allAlerts;
        enabled = true;
        await messaging.setAutoInitEnabled(true);
      } catch (_) {
        _failed();
      } finally {
        busy = false;
        if (!_disposed) notifyListeners();
      }
    });
    return _tail;
  }

  @override
  void dispose() {
    _disposed = true;
    _refresh?.cancel();
    super.dispose();
  }
}
