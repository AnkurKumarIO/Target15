import 'package:college_buddy/core/router/app_routes.dart';
import '../../profile/presentation/profile_controller.dart';
import '../../cr/data/cr_providers.dart';
import '../../main_page/data/campus_feed_providers.dart';
import '../../roles/presentation/role_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/models/notification_model.dart';
import '../data/notifications_repository.dart';

/// Tracks notification IDs that were marked read locally so badges and dots
/// disappear immediately before the realtime stream catches up.
final optimisticReadNotificationIdsProvider = StateProvider<Set<String>>((ref) {
  ref.watch(currentUserProvider);
  return const <String>{};
});

/// Tracks notification IDs staged for deletion (pending Undo or DB removal)
/// so they disappear immediately from the inbox, bell badge, and nav dots.
final pendingDeletedNotificationIdsProvider =
    StateNotifierProvider<NotificationDeletionNotifier, Set<String>>((ref) {
  ref.watch(currentUserProvider);
  return NotificationDeletionNotifier(ref);
});

class NotificationDeletionNotifier extends StateNotifier<Set<String>> {
  NotificationDeletionNotifier(this._ref) : super(const <String>{});

  final Ref _ref;

  /// Temporarily hides [ids] while the Undo SnackBar is open.
  void stage(Set<String> ids) {
    if (!mounted || ids.isEmpty) return;
    state = {...state, ...ids};
  }

  /// Restores [ids] when the user taps Undo.
  void undo(Set<String> ids) {
    if (!mounted || ids.isEmpty) return;
    state = state.difference(ids);
  }

  /// Persists deletion for any IDs in [ids] that were not undone.
  Future<bool> commit(Set<String> ids) async {
    if (!mounted || ids.isEmpty) return true;
    final stillPending = ids.intersection(state);
    if (stillPending.isEmpty) return true;

    final user = _ref.read(currentUserProvider);
    if (user == null) {
      state = state.difference(stillPending);
      return true;
    }

    try {
      await _ref
          .read(notificationsActionsProvider)
          .deleteIds(user.id, stillPending);
      if (!mounted) return true;
      _ref.invalidate(notificationsControllerProvider);
      return true;
    } catch (_) {
      if (mounted) {
        state = state.difference(stillPending);
      }
      return false;
    }
  }
}

/// Tracks the currently visible bottom-navigation branch in [AppShell].
/// 0=Clubs, 1=Academics, 2=Home, 3=Lost & Found, 4=Sports; null when rendered
/// outside [AppShell].
final activeShellBranchProvider = StateProvider<int?>((ref) => null);

const inboxPageSize = 40;
final inboxWindowProvider = StateProvider<int>((ref) {
  ref.watch(currentUserProvider);
  return inboxPageSize;
});

/// Streams notifications in real-time for the current user.
final notificationsControllerProvider =
    StreamProvider<List<NotificationModel>>((ref) {
  final user = ref.watch(currentUserProvider);
  final supabase = ref.watch(supabaseClientProvider);

  if (user == null) return Stream.value([]);

  final limit = ref.watch(inboxWindowProvider);
  return supabase
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .order('created_at', ascending: false)
      .limit(inboxPageSize)
      .asyncMap((rows) async {
        // Keep unread items outside the recent window for route badges.
        final byId = {
          for (final row in rows)
            row['id']: NotificationModel.fromDatabaseJson(row)
        };
        if (rows.length >= inboxPageSize) {
          for (int offset = inboxPageSize;
              offset < limit;
              offset += inboxPageSize) {
            final older = await supabase
                .from('notifications')
                .select()
                .eq('user_id', user.id)
                .order('created_at', ascending: false)
                .order('id')
                .range(offset, offset + inboxPageSize - 1);
            for (final row in older) {
              byId.putIfAbsent(
                  row['id'], () => NotificationModel.fromDatabaseJson(row));
            }
            if (older.length < inboxPageSize) break;
          }
        }
        if (byId.length >= limit) {
          for (int offset = 0;; offset += 200) {
            final unread = await supabase
                .from('notifications')
                .select('id,user_id,type,post_id,target_route,created_at')
                .eq('user_id', user.id)
                .eq('is_read', false)
                .order('created_at', ascending: false)
                .order('id')
                .range(offset, offset + 199);
            for (final row in unread) {
              byId.putIfAbsent(
                  row['id'], () => NotificationModel.fromDatabaseJson(row));
            }
            if (unread.length < 200) break;
          }
        }
        return byId.values.toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      });
});

/// All currently unread notifications (excluding optimistically cleared or
/// pending-deleted IDs).
final unreadNotificationsProvider = Provider<List<NotificationModel>>((ref) {
  final state = ref.watch(notificationsControllerProvider);
  final optimisticIds = ref.watch(optimisticReadNotificationIdsProvider);
  final pendingDeletedIds = ref.watch(pendingDeletedNotificationIdsProvider);
  return state.maybeWhen(
    data: (notifications) => notifications
        .where((n) =>
            !n.isRead &&
            !optimisticIds.contains(n.id) &&
            !pendingDeletedIds.contains(n.id))
        .toList(),
    orElse: () => const <NotificationModel>[],
  );
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  return ref.watch(unreadNotificationsProvider).length;
});

// ── Section & tab unread red-dot providers ───────────────────────────────────

final hasUnreadAcademicsClassProvider = Provider<bool>((ref) {
  return ref
      .watch(unreadNotificationsProvider)
      .any((n) => n.effectiveRoute == '/academics');
});

final hasUnreadAcademicsDeptProvider = Provider<bool>((ref) {
  return ref
      .watch(unreadNotificationsProvider)
      .any((n) => n.effectiveRoute == '/dept-notices');
});

final hasUnreadAcademicsTnpProvider = Provider<bool>((ref) {
  return ref
      .watch(unreadNotificationsProvider)
      .any((n) => n.effectiveRoute == '/tnp');
});

final hasUnreadAcademicsAnyProvider = Provider<bool>((ref) {
  return ref.watch(hasUnreadAcademicsClassProvider) ||
      ref.watch(hasUnreadAcademicsDeptProvider) ||
      ref.watch(hasUnreadAcademicsTnpProvider);
});

final unreadClubIdsProvider = Provider<Set<String>>((ref) {
  final ids = <String>{};
  for (final n in ref.watch(unreadNotificationsProvider)) {
    final route = n.effectiveRoute;
    if (route.startsWith('/clubs/')) {
      final id = route.substring('/clubs/'.length);
      if (id.isNotEmpty) ids.add(id);
    }
  }
  return ids;
});

final hasUnreadClubsAnyProvider = Provider<bool>((ref) {
  if (ref.watch(unreadClubIdsProvider).isNotEmpty) return true;
  return ref
      .watch(unreadNotificationsProvider)
      .any((n) => n.effectiveRoute == '/clubs');
});

final hasUnreadSportsMainProvider = Provider<bool>((ref) {
  return ref
      .watch(unreadNotificationsProvider)
      .any((n) => n.effectiveRoute == '/sports-feed');
});

final hasUnreadIntramuralProvider = Provider<bool>((ref) {
  return ref
      .watch(unreadNotificationsProvider)
      .any((n) => n.effectiveRoute == '/sports');
});

final hasUnreadSportsAnyProvider = Provider<bool>((ref) {
  return ref.watch(hasUnreadSportsMainProvider) ||
      ref.watch(hasUnreadIntramuralProvider);
});

final hasUnreadLostFoundProvider = Provider<bool>((ref) {
  return ref
      .watch(unreadNotificationsProvider)
      .any((n) => n.effectiveRoute == '/lost-found');
});

final hasUnreadPersonalMentorProvider = Provider<bool>((ref) => ref
    .watch(unreadNotificationsProvider)
    .any((n) => n.effectiveRoute == AppRoutes.mentorship));

final hasUnreadCommonMentorProvider = Provider<bool>((ref) => ref
    .watch(unreadNotificationsProvider)
    .any((n) => n.effectiveRoute == AppRoutes.commonMentorship));

final hasUnreadMentorshipProvider = Provider<bool>((ref) =>
    ref.watch(hasUnreadPersonalMentorProvider) ||
    ref.watch(hasUnreadCommonMentorProvider));

final notificationsActionsProvider = Provider<NotificationsRepository>((ref) {
  return ref.watch(notificationsRepositoryProvider);
});

/// Marks all unread notifications whose [NotificationModel.effectiveRoute]
/// matches any route in [targetRoutes] as read (optimistically + in Supabase).
Future<void> markNotificationsReadForRoutes(
  WidgetRef ref,
  Iterable<String> targetRoutes,
) async {
  final routeSet = targetRoutes.toSet();
  if (routeSet.isEmpty) return;

  final matchingIds = ref
      .read(unreadNotificationsProvider)
      .where((n) => routeSet.contains(n.effectiveRoute))
      .map((n) => n.id)
      .toSet();
  if (matchingIds.isEmpty) return;

  await markNotificationIdsAsRead(ref, matchingIds);
}

/// Schedules [markNotificationsReadForRoutes] after the current frame when
/// [shouldMark] is true and [route] currently has unread notifications.
void scheduleMarkRoutesRead(
  BuildContext context,
  WidgetRef ref, {
  required bool shouldMark,
  required List<String> routes,
}) {
  if (!shouldMark || routes.isEmpty) return;
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
  final routeSet = routes.toSet();
  final hasMatching = ref
      .read(unreadNotificationsProvider)
      .any((n) => routeSet.contains(n.effectiveRoute));
  if (!hasMatching) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    markNotificationsReadForRoutes(ref, routes);
  });
}

/// Marks a specific set of notification IDs as read optimistically and in Supabase.
Future<void> markNotificationIdsAsRead(
  WidgetRef ref,
  Set<String> ids,
) async {
  if (ids.isEmpty) return;

  final optimisticNotifier =
      ref.read(optimisticReadNotificationIdsProvider.notifier);
  optimisticNotifier.state = {...optimisticNotifier.state, ...ids};

  final user = ref.read(currentUserProvider);
  if (user == null) return;

  try {
    await ref.read(notificationsActionsProvider).markIdsAsRead(user.id, ids);
    if (ref.context.mounted) {
      ref.invalidate(notificationsControllerProvider);
    }
  } catch (_) {
    // Roll back optimistic clear only if persistence failed.
    if (ref.context.mounted) {
      optimisticNotifier.state = optimisticNotifier.state.difference(ids);
    }
  }
}

/// Maps a notification's [NotificationModel.effectiveRoute] to the appropriate
/// destination for the current user. Normal students (or users in Student View)
/// are routed into the student shell tabs (e.g. `/academics?tab=dept`,
/// `/academics?tab=tnp`, `/sports`) instead of role-only screens.
String resolveNotificationNavigationRoute(
  NotificationModel item,
  UserRolesState? rolesState, {
  bool isStudentView = false,
}) {
  final route = item.effectiveRoute;
  switch (route) {
    case '/dept-notices':
      if (!isStudentView &&
          (rolesState != null &&
              (rolesState.canOpenDeptNoticesDashboard ||
                  rolesState.isDeptCouncilLead ||
                  rolesState.isAdmin))) {
        return '/dept-notices';
      }
      return '/academics?tab=dept';
    case '/tnp':
      if (!isStudentView && (rolesState?.isTnpRep ?? false)) {
        return '/tnp';
      }
      return '/academics?tab=tnp';
    case '/sports-feed':
      if (!isStudentView && (rolesState?.isSportsSec ?? false)) {
        return '/sports-feed';
      }
      return '/sports';
    case '/sports':
      return '/sports?tab=intramural';
    case '/cr/sections':
      return !isStudentView && (rolesState?.canReviewSections ?? false)
          ? '/cr/sections' : '/main-page';
    case '/council/dashboard':
      if (rolesState != null && rolesState.isCouncilMember) {
        return '/council/dashboard';
      }
      return '/main-page';
    case '/mentor/dashboard':
      if (!isStudentView &&
          rolesState != null &&
          (rolesState.isStudentMentor || rolesState.isAdmin)) {
        return '/mentor/dashboard';
      }
      return '/main-page';
    default:
      return route;
  }
}

/// True if [route] targets one of the 5 bottom-navigation shell branches.
bool isShellTabNotificationRoute(String route) {
  final path = Uri.tryParse(route)?.path ?? route;
  return const {
    '/clubs',
    '/academics',
    '/main-page',
    '/sports',
    '/profile',
  }.contains(path);
}

void refreshNotificationTarget(WidgetRef ref, NotificationModel item) {
  final route = item.effectiveRoute;
  if (route == '/profile') ref.invalidate(currentProfileProvider);
  if (route == '/cr/sections') ref.invalidate(crSectionInboxProvider);
  if (route == '/my-posts') ref.invalidate(myPostsProvider);
  if (route.startsWith('/post/')) {
    final id = route.split('/').last;
    ref.invalidate(postDetailProvider(id));
    ref.invalidate(postChangesProvider(id));
  }
}
