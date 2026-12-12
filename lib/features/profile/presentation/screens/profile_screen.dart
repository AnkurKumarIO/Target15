import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../../main_page/data/campus_feed_providers.dart';
import '../../../roles/presentation/role_provider.dart';
import '../profile_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final rawRoles = ref.watch(currentUserRolesProvider).value;
    final hasClubRole = ref.watch(hasClubPostingRoleProvider).value ?? false;
    final rolesAsync = ref.watch(effectiveUserRolesProvider);
    final isStudentMode = ref.watch(studentViewModeProvider);
    final showViewModeToggle =
        (rawRoles?.hasAnyElevatedRole ?? false) || hasClubRole;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Profile',
            onPressed: () {
              context.push(AppRoutes.editProfile);
            },
          ),
        ],
      ),
      body: profileAsync.when(
        data: (profile) {
          if (profile == null) {
            return const ErrorView(message: 'Profile not found');
          }

          final initials = (profile.fullName ?? 'U')
              .split(' ')
              .take(2)
              .map((e) => e.isNotEmpty ? e[0] : '')
              .join()
              .toUpperCase();

          return SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: Column(
              children: [
                // Avatar Header
                CircleAvatar(
                  radius: 44,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  child: Text(
                    initials,
                    style: AppTextStyles.displayMedium.copyWith(
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                ),
                AppSpacing.gapH16,
                Text(
                  profile.fullName ?? 'Campus Student',
                  style: AppTextStyles.displayMedium,
                  textAlign: TextAlign.center,
                ),
                AppSpacing.gapH4,
                Text(
                  profile.email,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.7),
                  ),
                ),
                AppSpacing.gapH16,

                // Role Badges
                rolesAsync.when(
                  data: (rolesState) {
                    final names = rolesState.roleNames;
                    if (names.isEmpty) return const SizedBox.shrink();
                    return Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.center,
                      children: names.map((name) {
                        final accentColor =
                            Theme.of(context).colorScheme.primary;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.1),
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusFull),
                            border: Border.all(
                              color: accentColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            name,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: accentColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                AppSpacing.gapH16,

                if (showViewModeToggle) ...[
                  _ViewModeToggleCard(
                    isStudentMode: isStudentMode,
                    roleModeLabel: (rawRoles?.hasAnyElevatedRole ?? false)
                        ? rawRoles!.primaryRoleModeLabel
                        : 'Club Mode',
                    showDrShortcut:
                        !isStudentMode && (rawRoles?.isDeptCouncilLead ?? false),
                    showCrShortcut:
                        !isStudentMode && (rawRoles?.isCr ?? false),
                    onToggle: (val) {
                      ref.read(studentViewModeProvider.notifier).state = val;
                    },
                    onOpenDrDashboard: () => context.go(AppRoutes.drDashboard),
                    onOpenCrDashboard: () => context.go(AppRoutes.crDashboard),
                  ),
                  AppSpacing.gapH16,
                ],

                // Academic Details Card
                Card(
                  child: Padding(
                    padding: AppSpacing.paddingMd,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Academic Details',
                            style: AppTextStyles.titleMedium),
                        const Divider(height: 24),
                        _buildInfoRow(
                          context: context,
                          icon: Icons.badge_outlined,
                          label: 'Roll Number',
                          value: profile.rollNo ?? 'Not Set',
                        ),
                        AppSpacing.gapH12,
                        _buildInfoRow(
                          context: context,
                          icon: Icons.account_balance_outlined,
                          label: 'Department',
                          value: profile.department?.name ??
                              profile.department?.code ??
                              'Not Set',
                        ),
                        AppSpacing.gapH12,
                        _buildInfoRow(
                          context: context,
                          icon: Icons.school_outlined,
                          label: 'Year of Study',
                          value: profile.year != null
                              ? '${profile.year} Year'
                              : 'Not Set',
                        ),
                        AppSpacing.gapH12,
                        _buildInfoRow(
                          context: context,
                          icon: Icons.groups_outlined,
                          label: 'Class / Section',
                          value: profile.classModel?.displayName ?? 'Not Set',
                        ),
                      ],
                    ),
                  ),
                ),
                AppSpacing.gapH24,

                // Edit Button
                AppButton(
                  label: 'Edit Academic Info',
                  variant: AppButtonVariant.secondary,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => context.push(AppRoutes.editProfile),
                ),
              ],
            ),
          );
        },
        loading: () => const LoadingView(message: 'Loading profile...'),
        error: (e, _) => ErrorView(
          message: e.toString(),
          onRetry: () =>
              ref.read(currentProfileProvider.notifier).loadProfile(),
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        AppSpacing.gapW12,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.labelSmall.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.6),
                ),
              ),
              Text(
                value,
                style: AppTextStyles.bodyMedium
                    .copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ViewModeToggleCard extends StatelessWidget {
  const _ViewModeToggleCard({
    required this.isStudentMode,
    required this.roleModeLabel,
    required this.showDrShortcut,
    required this.showCrShortcut,
    required this.onToggle,
    required this.onOpenDrDashboard,
    required this.onOpenCrDashboard,
  });

  final bool isStudentMode;
  final String roleModeLabel;
  final bool showDrShortcut;
  final bool showCrShortcut;
  final ValueChanged<bool> onToggle;
  final VoidCallback onOpenDrDashboard;
  final VoidCallback onOpenCrDashboard;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final activeLabel = isStudentMode ? 'Student Mode' : roleModeLabel;

    return Card(
      child: Padding(
        padding: AppSpacing.paddingMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.swap_horiz_rounded,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
                AppSpacing.gapW8,
                const Text('View Mode', style: AppTextStyles.titleMedium),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: infoColor.withValues(alpha: 0.12),
                    borderRadius:
                        BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Text(
                    activeLabel,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: infoColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Student Mode',
                style: AppTextStyles.titleSmall,
              ),
              subtitle: Text(
                isStudentMode
                    ? 'Viewing the app as a normal student. Turn off to restore $roleModeLabel.'
                    : 'Switch on to hide $roleModeLabel controls and preview Student Mode.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.adaptiveTextMuted(brightness),
                ),
              ),
              value: isStudentMode,
              onChanged: onToggle,
            ),
            if (showDrShortcut) ...[
              AppSpacing.gapH8,
              AppButton(
                label: 'Open DR Dashboard',
                variant: AppButtonVariant.secondary,
                icon: const Icon(Icons.business_rounded, size: 18),
                onPressed: onOpenDrDashboard,
              ),
            ],
            if (showCrShortcut) ...[
              AppSpacing.gapH8,
              AppButton(
                label: 'Open CR Dashboard',
                variant: AppButtonVariant.secondary,
                icon: const Icon(Icons.assignment_ind_rounded, size: 18),
                onPressed: onOpenCrDashboard,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
