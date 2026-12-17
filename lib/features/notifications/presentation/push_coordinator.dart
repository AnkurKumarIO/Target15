import 'phone_categories.dart';
import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../main_page/data/campus_feed_providers.dart';
import '../data/review_push.dart';
import '../../shell/presentation/widgets/permission_prompt.dart';
import 'notifications_controller.dart';

class PushCoordinator extends ConsumerStatefulWidget {
  const PushCoordinator({required this.router, required this.child, super.key});
  final GoRouter router;
  final Widget child;
  @override
  ConsumerState<PushCoordinator> createState() => _PushCoordinatorState();
}

class _PushCoordinatorState extends ConsumerState<PushCoordinator> {
  static const _alerts = MethodChannel('college_buddy/inbox');
  StreamSubscription<RemoteMessage>? _opened, _received;
  late final AppLifecycleListener _lifecycle;
  String? _pending;
  bool _opening = false;
  bool _checkingPermissions = false;
  bool _paused = false;

  Future<void> _checkPermissions() async {
    if (!mounted ||
        _checkingPermissions ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _checkingPermissions = true;
    try {
      final sdk = await _alerts.invokeMethod<int>('sdkInt');
      if (!mounted || sdk == null) return;
      final overlay =
          widget.router.routerDelegate.navigatorKey.currentState?.overlay;
      if (overlay == null) return;
      await PermissionPrompt.checkAndPrompt(
        overlay.context,
        sdk: sdk,
        onNotificationsAllowed: () {
          if (mounted) ref.read(reviewPushProvider).allowFromSetup();
        },
      );
    } on PlatformException {
      debugPrint('Android permission check unavailable.');
    } on MissingPluginException {
      debugPrint('Android permission channel unavailable.');
    } finally {
      _checkingPermissions = false;
    }
  }

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_tryOpen);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPermissions());
    _lifecycle = AppLifecycleListener(
        onPause: () => _paused = true,
        onResume: () {
          if (_paused) _checkPermissions();
          _paused = false;
          ref.invalidate(notificationsControllerProvider);
          ref.read(reviewPushProvider).sync();
          _tryOpen();
        });
    _start();
  }

  Future<void> _start() async {
    final push = ref.read(reviewPushProvider);
    await push.initialize();
    if (!mounted || !push.available) return;
    _alerts.setMethodCallHandler((call) async {
      if (mounted && call.method == 'tap') _openId(call.arguments as String?);
    });
    _received = FirebaseMessaging.onMessage.listen((message) async {
      if (!mounted || !push.enabled) return;
      ref.invalidate(notificationsControllerProvider);
      ref.invalidate(myPostsProvider);
      final id = message.data['notification_id'];
      if (id is! String || message.notification == null) return;
      try {
        await _alerts.invokeMethod<void>('show', {
          'id': id,
          'title': message.notification!.title,
          'body': message.notification!.body,
        });
      } on PlatformException {
        debugPrint('Could not display foreground phone alert.');
      }
    });
    _opened = FirebaseMessaging.onMessageOpenedApp.listen(_queue);
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (mounted && initial != null) _queue(initial);
      final localId = await _alerts.invokeMethod<String>('initialTap');
      if (mounted && localId != null) _openId(localId);
    } catch (_) {
      debugPrint('Could not restore notification tap.');
    }
  }

  void _queue(RemoteMessage message) =>
      _openId(message.data['notification_id'] as String?);

  void _openId(String? id) {
    _pending = id;
    _tryOpen();
  }

  Future<void> _tryOpen() async {
    final id = _pending;
    if (!mounted || _opening || id == null) return;
    final uid = ref.read(currentUserProvider)?.id;
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    if (uid == null ||
        const [
          '',
          AppRoutes.login,
          AppRoutes.otp,
          AppRoutes.createPassword,
          AppRoutes.onboarding,
          AppRoutes.rolePicker
        ].contains(path)) {
      return;
    }
    _opening = true;
    _pending = null;
    try {
      final repo = ref.read(notificationsActionsProvider);
      final item = await repo.find(uid, id);
      if (!mounted ||
          ref.read(currentUserProvider)?.id != uid ||
          item == null) {
        return;
      }
      refreshNotificationTarget(ref, item);
      final route = item.effectiveRoute;
      final destination = route.isEmpty ? AppRoutes.notifications : route;
      if (widget.router.routerDelegate.currentConfiguration.uri.path !=
          destination) {
        widget.router.push(destination);
      }
      await repo.markAsRead(id);
    } catch (_) {
      if (mounted && ref.read(currentUserProvider)?.id == uid) {
        ref.invalidate(notificationsControllerProvider);
        // A failed fetch leaves the notification available in the inbox.
      }
    } finally {
      _opening = false;
      if (mounted && _pending != null) _tryOpen();
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_tryOpen);
    _lifecycle.dispose();
    _alerts.setMethodCallHandler(null);
    _opened?.cancel();
    _received?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(currentUserProvider.select((user) => user?.id),
        (previous, next) {
      if (previous != null) _pending = null;
      ref.read(reviewPushProvider).sync();
    });
    return widget.child;
  }
}

class ReviewPushTile extends ConsumerWidget {
  const ReviewPushTile({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final push = ref.watch(reviewPushProvider);
    if (!push.available) return const SizedBox.shrink();
    return Card(
        child: Column(children: [
      SwitchListTile(
        title: const Text('Phone alerts'),
        subtitle: const Text(
            'Show selected inbox alerts on this phone, including the lock screen if allowed.'),
        value: push.inboxEnabled,
        onChanged: push.busy ? null : (value) => push.sync(optIn: value),
      ),
      if (push.inboxEnabled) const PhoneCategories(),
      if (push.enabled && !push.inboxEnabled)
        ListTile(
          title: const Text('Submission alerts only'),
          trailing: TextButton(
            onPressed: push.busy ? null : () => push.sync(optIn: false),
            child: const Text('Turn off'),
          ),
        ),
      if (push.error != null)
        ListTile(
          title: Text(push.error!),
          trailing: const TextButton(
              onPressed: openAppSettings, child: Text('Android settings')),
        ),
    ]));
  }
}
