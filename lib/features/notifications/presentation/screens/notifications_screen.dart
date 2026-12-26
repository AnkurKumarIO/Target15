import 'package:college_buddy/core/widgets/content_width.dart';
import '../push_coordinator.dart';
import 'package:material_ui/material_ui.dart';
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

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final Set<String> _selectedIds = <String>{};

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _deleteWithUndo(Set<String> ids, {required String message}) {
    if (ids.isEmpty) return;
    final targetIds = Set<String>.from(ids);
    final notifier = ref.read(pendingDeletedNotificationIdsProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    if (_selectedIds.isNotEmpty) {
      setState(() => _selectedIds.clear());
    }
    notifier.stage(targetIds);
    messenger.hideCurrentSnackBar();

    final controller = messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        persist: false,
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () => notifier.undo(targetIds),
        ),
      ),
    );

    controller.closed.then((reason) async {
      if (reason != SnackBarClosedReason.action) {
        final ok = await notifier.commit(targetIds);
        if (!ok && messenger.mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Could not delete notification(s). Try again.'),
            ),
          );
        }
      }
    });
  }

  Widget _buildSwipeBackground(
    ColorScheme colorScheme,
    Alignment alignment,
  ) {
    return Container(
      color: colorScheme.errorContainer,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Icon(
        Icons.delete_outline,
        color: colorScheme.onErrorContainer,
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    final local = dt.toLocal();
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
    return '${local.day} ${months[local.month - 1]}';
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
      case AppNotificationType.match:
      case AppNotificationType.adminAnnouncement:
        return AppColors.adaptiveInfo(brightness);
      case AppNotificationType.general:
        return AppColors.adaptiveTextSecondary(brightness);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(notificationsControllerProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final pendingDeletedIds = ref.watch(pendingDeletedNotificationIdsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    final allNotifications =
        notificationsAsync.valueOrNull ?? const <NotificationModel>[];
    final window = ref.watch(inboxWindowProvider);
    final more = allNotifications.where((n) => !n.badgeOnly).length >= window;
    final visibleNotifications = allNotifications
        .where((n) => !n.badgeOnly && !pendingDeletedIds.contains(n.id))
        .toList();
    final visibleIds = visibleNotifications.map((n) => n.id).toSet();
    final activeSelected = _selectedIds.intersection(visibleIds);
    final inSelectionMode = activeSelected.isNotEmpty;
    final allSelected = visibleNotifications.isNotEmpty &&
        activeSelected.length == visibleNotifications.length;

    return PopScope(
      canPop: !inSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && inSelectionMode) {
          setState(() => _selectedIds.clear());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          leading: inSelectionMode
              ? IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Cancel selection',
                  onPressed: () => setState(() => _selectedIds.clear()),
                )
              : null,
          title: Text(
            inSelectionMode
                ? '${activeSelected.length} selected'
                : 'Notifications',
            style: AppTextStyles.titleMedium,
          ),
          actions: inSelectionMode
              ? [
                  IconButton(
                    icon: Icon(
                      allSelected ? Icons.deselect : Icons.select_all,
                      color: textSecondary,
                    ),
                    tooltip: allSelected ? 'Deselect all' : 'Select all',
                    onPressed: () {
                      setState(() {
                        if (allSelected) {
                          _selectedIds.clear();
                        } else {
                          _selectedIds
                            ..clear()
                            ..addAll(visibleIds);
                        }
                      });
                    },
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: colorScheme.error),
                    tooltip: 'Delete selected',
                    onPressed: () => _deleteWithUndo(
                      activeSelected,
                      message: activeSelected.length == 1
                          ? 'Notification deleted'
                          : '${activeSelected.length} notifications deleted',
                    ),
                  ),
                  AppSpacing.gapW8,
                ]
              : [
                  if (unreadCount > 0)
                    TextButton.icon(
                      icon:
                          Icon(Icons.done_all, size: 16, color: textSecondary),
                      label: Text(
                        'Mark all read',
                        style: TextStyle(fontSize: 12, color: textSecondary),
                      ),
                      onPressed: () async {
                        final repo = ref.read(notificationsActionsProvider);
                        final user = ref.read(currentUserProvider);
                        if (user == null || visibleNotifications.isEmpty) {
                          return;
                        }
                        final unreadIds = allNotifications
                            .where((n) => !n.isRead)
                            .map((n) => n.id)
                            .toSet();
                        if (unreadIds.isEmpty) return;
                        final optNotifier = ref.read(
                            optimisticReadNotificationIdsProvider.notifier);
                        optNotifier.state = {
                          ...optNotifier.state,
                          ...unreadIds,
                        };
                        try {
                          await repo.markAllAsRead(
                              user.id, visibleNotifications.first.createdAt);
                          if (context.mounted) {
                            ref.invalidate(notificationsControllerProvider);
                          }
                        } catch (_) {
                          if (context.mounted) {
                            optNotifier.state =
                                optNotifier.state.difference(unreadIds);
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Could not mark all read. Try again.')));
                          }
                        }
                      },
                    ),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert, color: textSecondary),
                    tooltip: 'More options',
                    onSelected: (value) {
                      if (value == 'clear_all') {
                        _deleteWithUndo(
                          visibleIds,
                          message: 'All notifications cleared',
                        );
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'clear_all',
                        enabled: visibleNotifications.isNotEmpty,
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_sweep_outlined,
                              size: 18,
                              color: visibleNotifications.isNotEmpty
                                  ? colorScheme.error
                                  : textSecondary,
                            ),
                            AppSpacing.gapW12,
                            const Expanded(
                              child: Text('Clear all notifications'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.gapW8,
                ],
        ),
        body: ContentWidth(
            child: Column(children: [
          const ReviewPushTile(),
          Expanded(
              child: notificationsAsync.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                message: 'Unable to refresh notifications.',
                onRetry: () => ref.invalidate(notificationsControllerProvider)),
            data: (_) {
              if (visibleNotifications.isEmpty) {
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
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                  itemCount: visibleNotifications.length + (more ? 1 : 0),
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (index == visibleNotifications.length) {
                      return TextButton(
                          onPressed: () => ref
                              .read(inboxWindowProvider.notifier)
                              .state += inboxPageSize,
                          child: const Text('Load earlier notifications'));
                    }
                    final item = visibleNotifications[index];
                    final isSelected = activeSelected.contains(item.id);
                    final iconColor = _getIconColor(item.type, brightness);
                    final icon = _getIcon(item.type);

                    return Dismissible(
                      key: ValueKey('notif_${item.id}'),
                      direction: inSelectionMode
                          ? DismissDirection.none
                          : DismissDirection.horizontal,
                      background: _buildSwipeBackground(
                        colorScheme,
                        Alignment.centerLeft,
                      ),
                      secondaryBackground: _buildSwipeBackground(
                        colorScheme,
                        Alignment.centerRight,
                      ),
                      onDismissed: (_) => _deleteWithUndo(
                        {item.id},
                        message: 'Notification deleted',
                      ),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                                color: isSelected
                                    ? colorScheme.primary
                                    : !item.isRead
                                        ? (brightness == Brightness.dark
                                                ? AppColors.gold
                                                : AppColors.bronze)
                                            .withValues(alpha: .6)
                                        : borderColor)),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        tileColor: isSelected
                            ? colorScheme.primaryContainer
                            : item.isRead
                                ? colorScheme.surface
                                : Color.alphaBlend(
                                    AppColors.bannerGold(brightness)
                                        .withValues(alpha: .09),
                                    colorScheme.surface),
                        leading: isSelected
                            ? Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.check,
                                  color: colorScheme.onPrimary,
                                  size: 22,
                                ),
                              )
                            : Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: iconColor.withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: iconColor.withValues(
                                              alpha: 0.25)),
                                    ),
                                    child:
                                        Icon(icon, color: iconColor, size: 22),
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
                        onLongPress: () => _toggleSelection(item.id),
                        onTap: () async {
                          if (inSelectionMode) {
                            _toggleSelection(item.id);
                            return;
                          }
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
                                        content: Text(
                                            'Read status was not saved.')));
                              }
                            }
                          }
                          if (!context.mounted) return;
                          refreshNotificationTarget(ref, item);
                          final rawRoles =
                              ref.read(rawUserRolesProvider).asData?.value;
                          final rolesState = ref
                              .read(effectiveUserRolesProvider)
                              .asData
                              ?.value;
                          final isStudentView =
                              ref.read(studentViewModeProvider);
                          final route =
                              item.effectiveRoute == '/council/dashboard'
                                  ? resolveNotificationNavigationRoute(
                                      item,
                                      rawRoles,
                                      isStudentView: false,
                                    )
                                  : resolveNotificationNavigationRoute(
                                      item,
                                      rolesState,
                                      isStudentView: isStudentView,
                                    );
                          if (route.isNotEmpty && context.mounted) {
                            if (route == '/council/dashboard') {
                              ref.read(studentViewModeProvider.notifier).state =
                                  false;
                              ref
                                  .read(clubHeadViewModeProvider.notifier)
                                  .state = false;
                              ref
                                  .read(activeClubRoleTypeProvider.notifier)
                                  .state = '';
                              ref.read(activeDashboardProvider.notifier).state =
                                  route;
                              context.go(route);
                            } else if (isShellTabNotificationRoute(route)) {
                              context.go(route);
                            } else {
                              context.push(route);
                            }
                          }
                        },
                      ),
                    );
                  },
                ),
              );
            },
          )),
        ])),
      ),
    );
  }
}
