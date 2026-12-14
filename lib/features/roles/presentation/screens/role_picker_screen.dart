import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import '../role_provider.dart';

/// Shown after login when a user holds multiple elevated roles.
/// Lets them choose which dashboard to open — they can switch later
/// from the app shell or profile screen.
class RolePickerScreen extends ConsumerWidget {
  const RolePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rolesAsync  = ref.watch(currentUserRolesProvider);
    final theme       = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness  = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Icon
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color:
                              colorScheme.primary.withValues(alpha: 0.2)),
                    ),
                    child: Icon(
                      Icons.switch_account_outlined,
                      size: 36,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'You hold multiple roles',
                    style: AppTextStyles.titleLarge.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.adaptiveTextPrimary(brightness),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Which dashboard would you like to open?',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.adaptiveTextSecondary(brightness),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),

                  rolesAsync.when(
                    loading: () => const LoadingView(),
                    error:   (e, _) => Text('Error: $e'),
                    data:    (rolesState) {
                      final options = _buildOptions(rolesState);
                      return Column(
                        children: options.map((opt) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _DashboardOptionCard(
                              option:      opt,
                              borderColor: borderColor,
                              onTap: () {
                                ref.read(studentViewModeProvider.notifier).state = false;
                                final isClubRole = opt.roleType == 'head' || opt.roleType == 'core';
                                ref.read(clubHeadViewModeProvider.notifier).state = isClubRole;
                                ref.read(activeClubRoleTypeProvider.notifier).state = opt.roleType;
                                ref.read(activeDashboardProvider.notifier).state = opt.route;
                                // Navigate directly to manage for single-club roles
                                if (opt.roleType == 'head') {
                                  final clubIds = rolesState.clubsLedBy;
                                  if (clubIds.length == 1) {
                                    context.go('/clubs/${clubIds.first}/manage');
                                    return;
                                  }
                                } else if (opt.roleType == 'core') {
                                  final clubIds = rolesState.coreManagedClubIds;
                                  if (clubIds.length == 1) {
                                    context.go('/clubs/${clubIds.first}/manage');
                                    return;
                                  }
                                }
                                context.go(opt.route);
                              },
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),

                  const SizedBox(height: 24),
                  TextButton.icon(
                    onPressed: () {
                      ref.read(clubHeadViewModeProvider.notifier).state = false;
                      ref.read(activeClubRoleTypeProvider.notifier).state = '';
                      ref.read(studentViewModeProvider.notifier).state = true;
                      context.go(AppRoutes.mainPage);
                    },
                    icon: Icon(Icons.home_outlined,
                        size: 16,
                        color: AppColors.adaptiveTextSecondary(brightness)),
                    label: Text(
                      'Just go to campus feed',
                      style: TextStyle(
                          color: AppColors.adaptiveTextSecondary(brightness)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<_DashboardOption> _buildOptions(UserRolesState rolesState) {
    final opts = <_DashboardOption>[];

    if (rolesState.isAdmin) {
      opts.add(const _DashboardOption(
        route:    AppRoutes.adminDashboard,
        icon:     Icons.admin_panel_settings_outlined,
        label:    'Admin Console',
        subtitle: 'Manage users, structure, settings and releases',
        color:    AppColors.danger,
      ));
    }

    if (rolesState.isCouncilMember) {
      opts.add(const _DashboardOption(
        route:    AppRoutes.councilDashboard,
        icon:     Icons.how_to_reg_outlined,
        label:    'Student Council',
        subtitle: 'Approve campus posts, assign DRs and club heads',
        color:    AppColors.info,
      ));
    }

    if (rolesState.isCr) {
      opts.add(const _DashboardOption(
        route:    AppRoutes.crDashboard,
        icon:     Icons.assignment_ind_outlined,
        label:    'Class Representative',
        subtitle: 'Post class announcements and track your class roster',
        color:    AppColors.success,
      ));
    }

    if (rolesState.isDeptCouncilLead) {
      opts.add(const _DashboardOption(
        route:    AppRoutes.drDashboard,
        icon:     Icons.business_outlined,
        label:    'Department Representative',
        subtitle: 'Manage department council and publish branch notices',
        color:    AppColors.warning,
      ));
    }

    if (rolesState.canOpenDeptNoticesDashboard) {
      opts.add(const _DashboardOption(
        route:    AppRoutes.deptNoticesFeed,
        icon:     Icons.campaign_outlined,
        label:    'Department Notices',
        subtitle: 'View and post notices for your department',
        color:    AppColors.info,
      ));
    }

    if (rolesState.isClubHeadAnywhere) {
      final clubs = rolesState.clubsLedBy;
      opts.add(_DashboardOption(
        route:    AppRoutes.clubs,
        icon:     Icons.groups_outlined,
        label:    clubs.length == 1
            ? 'Club Head'
            : 'Club Head (${clubs.length} clubs)',
        subtitle: 'Manage your club, members and feed',
        color:    const Color(0xFF6C5CE7),
        roleType: 'head',
      ));
    }

    if (rolesState.coreManagedClubIds.isNotEmpty) {
      final clubs = rolesState.coreManagedClubIds;
      opts.add(_DashboardOption(
        route:    AppRoutes.clubs,
        icon:     Icons.group_add_outlined,
        label:    clubs.length == 1
            ? 'Core Member'
            : 'Core Member (${clubs.length} clubs)',
        subtitle: 'Manage members for your club',
        color:    const Color(0xFF00B894),
        roleType: 'core',
      ));
    }

    return opts;
  }
}

// ── Option data class ─────────────────────────────────────────────────────────

class _DashboardOption {
  const _DashboardOption({
    required this.route,
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    this.roleType = '',
  });

  final String   route;
  final IconData icon;
  final String   label;
  final String   subtitle;
  final Color    color;
  final String   roleType;
}

// ── Option card ───────────────────────────────────────────────────────────────

class _DashboardOptionCard extends StatelessWidget {
  const _DashboardOptionCard({
    required this.option,
    required this.borderColor,
    required this.onTap,
  });

  final _DashboardOption option;
  final Color            borderColor;
  final VoidCallback     onTap;

  @override
  Widget build(BuildContext context) {
    final theme      = Theme.of(context);
    final brightness = theme.brightness;

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: option.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: option.color.withValues(alpha: 0.25)),
                ),
                child: Icon(option.icon, color: option.color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.adaptiveTextPrimary(brightness),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color:
                            AppColors.adaptiveTextSecondary(brightness),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: AppColors.adaptiveTextSecondary(brightness),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
