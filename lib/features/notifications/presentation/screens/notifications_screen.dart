import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/models/notification_model.dart';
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
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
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
      case AppNotificationType.general:
        return Icons.notifications_outlined;
    }
  }

  Color _getIconColor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.postApproved:
        return AppColors.success;
      case AppNotificationType.postRejected:
        return AppColors.danger;
      case AppNotificationType.eventUpdated:
        return const Color(0xFF5B8FD4);
      case AppNotificationType.match:
        return const Color(0xFF8B6FD4);
      case AppNotificationType.general:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsControllerProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: const Text('Notifications', style: AppTextStyles.titleMedium),
        actions: [
          if (unreadCount > 0)
            TextButton.icon(
              icon: const Icon(Icons.done_all, size: 16, color: AppColors.textSecondary),
              label: const Text(
                'Mark all read',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              onPressed: () {
                ref.read(notificationsControllerProvider.notifier).markAllAsRead();
              },
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: notificationsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (notifications) {
          if (notifications.isEmpty) {
            return const EmptyView(
              icon: Icons.notifications_none_outlined,
              title: 'No Notifications Yet',
              subtitle: 'You are all caught up! Updates regarding post approvals, event changes, and Lost & Found will appear here.',
            );
          }

          return RefreshIndicator(
            color: AppColors.white,
            backgroundColor: AppColors.surface,
            onRefresh: () async {
              await ref.read(notificationsControllerProvider.notifier).load();
            },
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const Divider(
                color: AppColors.border,
                height: 1,
                indent: 16,
                endIndent: 16,
              ),
              itemBuilder: (context, index) {
                final item = notifications[index];
                final iconColor = _getIconColor(item.type);
                final icon = _getIcon(item.type);

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  tileColor: item.isRead
                      ? Colors.transparent
                      : AppColors.surface.withValues(alpha: 0.5),
                  leading: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: iconColor.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(color: iconColor.withValues(alpha: 0.25)),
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
                            decoration: const BoxDecoration(
                              color: AppColors.white,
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
                            fontWeight: item.isRead ? FontWeight.w500 : FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        _formatTime(item.createdAt),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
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
                        color: item.isRead ? AppColors.textSecondary : AppColors.textPrimary,
                        height: 1.35,
                      ),
                    ),
                  ),
                  onTap: () {
                    ref.read(notificationsControllerProvider.notifier).markAsRead(item.id);
                    final route = item.effectiveRoute;
                    if (route.isNotEmpty) {
                      context.push(route);
                    }
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

