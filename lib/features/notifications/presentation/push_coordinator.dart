import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../main_page/data/campus_feed_providers.dart';
import '../data/review_push.dart';
import 'notifications_controller.dart';

class PushCoordinator extends ConsumerStatefulWidget {
  const PushCoordinator({required this.router, required this.child, super.key});
  final GoRouter router;
  final Widget child;
  @override
  ConsumerState<PushCoordinator> createState() => _PushCoordinatorState();
}

class _PushCoordinatorState extends ConsumerState<PushCoordinator> {
  StreamSubscription<RemoteMessage>? _opened, _received;
  late final AppLifecycleListener _lifecycle;
  String? _pending;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_tryOpen);
    _lifecycle = AppLifecycleListener(onResume: () {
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
    _received = FirebaseMessaging.onMessage.listen((_) {
      ref.invalidate(notificationsControllerProvider);
      ref.invalidate(myPostsProvider);
    });
    _opened = FirebaseMessaging.onMessageOpenedApp.listen(_queue);
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (mounted && initial != null) _queue(initial);
    } catch (_) {
      debugPrint('Could not restore notification tap.');
    }
  }

  void _queue(RemoteMessage message) {
    _pending = message.data['notification_id'] as String?;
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
      widget.router.push(item.effectiveRoute);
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
        title: const Text('Submission alerts'),
        subtitle: const Text(
            'Notify this phone when a post is approved or rejected.'),
        value: push.enabled,
        onChanged: push.busy ? null : (value) => push.sync(optIn: value),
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
