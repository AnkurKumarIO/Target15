import '../push_coordinator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/models/notification_model.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../../roles/presentation/role_provider.dart';
import '../notifications_controller.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }

  IconData _getIcon(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.postApproved:
        return Icons.check_circle_outline;
      case AppNotificationType.postRejected:
        return Icons.error_outline;
      case AppNotificationType.eventUpdated:
        return Icons.edit_calendar_outlined;
      case AppNotificationType.match:
        return Icons.find_in_page_outlined;
      case AppNotificationType.adminAnnouncement:
        return Icons.campaign_outlined;
      case AppNotificationType.general:
        return Icons.notifications_outlined;
    }
  }

  Color _getIconColor(AppNotificationType type, Brightness brightness) {
    switch (type) {
      case AppNotificationType.postApproved:
        return AppColors.adaptiveSuccess(brightness);
      case AppNotificationType.postRejected:
        return AppColors.adaptiveDanger(brightness);
      case AppNotificationType.eventUpdated:
        return const Color(0xFF5B8FD4);
      case AppNotificationType.match:
        return const Color(0xFF8B6FD4);
      case AppNotificationType.adminAnnouncement:
        return const Color(0xFF5B8FD4);
      case AppNotificationType.general:
        return AppColors.adaptiveTextSecondary(brightness);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsControllerProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: const Text('Notifications', style: AppTextStyles.titleMedium),
        actions: [
          if (unreadCount > 0)
            TextButton.icon(
              icon: Icon(Icons.done_all, size: 16, color: textSecondary),
              label: Text(
                'Mark all read',
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
              onPressed: () async {
                final repo = ref.read(notificationsActionsProvider);
                final user = ref.read(currentUserProvider);
                final items = notificationsAsync.valueOrNull;
                if (user == null || items == null || items.isEmpty) return;
                final unreadIds =
                    items.where((n) => !n.isRead).map((n) => n.id).toSet();
                final optNotifier =
                    ref.read(optimisticReadNotificationIdsProvider.notifier);
                optNotifier.state = {...optNotifier.state, ...unreadIds};
                try {
                  await repo.markAllAsRead(user.id, items.first.createdAt);
                  if (context.mounted) {
                    ref.invalidate(notificationsControllerProvider);
                  }
                } catch (_) {
                  if (context.mounted) {
                    optNotifier.state =
                        optNotifier.state.difference(unreadIds);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Could not mark all read. Try again.')));
                  }
                }
              },
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        const ReviewPushTile(),
        Expanded(
            child: notificationsAsync.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
              message: 'Unable to refresh notifications.',
              onRetry: () => ref.invalidate(notificationsControllerProvider)),
          data: (notifications) {
            if (notifications.isEmpty) {
              return const EmptyView(
                icon: Icons.notifications_none_outlined,
                title: 'No Notifications Yet',
                subtitle:
                    'You are all caught up! Updates regarding post approvals, event changes, and Lost & Found will appear here.',
              );
            }

            return RefreshIndicator(
              color: colorScheme.primary,
              backgroundColor: colorScheme.surface,
              onRefresh: () async {
                ref.invalidate(notificationsControllerProvider);
              },
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: notifications.length,
                separatorBuilder: (_, __) => Divider(
                  color: borderColor,
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                ),
                itemBuilder: (context, index) {
                  final item = notifications[index];
                  final iconColor = _getIconColor(item.type, brightness);
                  final icon = _getIcon(item.type);

                  return ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    tileColor: item.isRead
                        ? Colors.transparent
                        : colorScheme.primary.withValues(alpha: 0.05),
                    leading: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: iconColor.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: iconColor.withValues(alpha: 0.25)),
                          ),
                          child: Icon(icon, color: iconColor, size: 22),
                        ),
                        if (!item.isRead)
                          Positioned(
                            top: 0,
                            right: 0,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: colorScheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: item.isRead
                                  ? FontWeight.w500
                                  : FontWeight.bold,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          _formatTime(item.createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        item.body,
                        style: TextStyle(
                          fontSize: 13,
                          color: item.isRead ? textSecondary : textPrimary,
                          height: 1.35,
                        ),
                      ),
                    ),
                    onTap: () async {
                      final repo = ref.read(notificationsActionsProvider);
                      if (!item.isRead) {
                        final optNotifier = ref.read(
                            optimisticReadNotificationIdsProvider.notifier);
                        optNotifier.state = {...optNotifier.state, item.id};
                        try {
                          await repo.markAsRead(item.id);
                          if (context.mounted) {
                            ref.invalidate(notificationsControllerProvider);
                          }
                        } catch (_) {
                          if (context.mounted) {
                            optNotifier.state =
                                optNotifier.state.difference({item.id});
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Read status was not saved.')));
                          }
                        }
                      }
                      if (!context.mounted) return;
                      refreshNotificationTarget(ref, item);
                      final rolesState =
                          ref.read(effectiveUserRolesProvider).value;
                      final isStudentView = ref.read(studentViewModeProvider);
                      final route = resolveNotificationNavigationRoute(
                        item,
                        rolesState,
                        isStudentView: isStudentView,
                      );
                      if (route.isNotEmpty && context.mounted) {
                        if (isShellTabNotificationRoute(route)) {
                          context.go(route);
                        } else {
                          context.push(route);
                        }
                      }
                    },
                  );
                },
              ),
            );
          },
        )),
      ]),
    );
  }
}
