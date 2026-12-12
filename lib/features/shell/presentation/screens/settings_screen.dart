import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/theme/theme_provider.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../roles/presentation/role_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _handleSignOut(BuildContext context, WidgetRef ref) async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Sign Out'),
        content: const Text(
            'Are you sure you want to sign out of College Buddy? You will need to sign in again via magic link.'),
        actions: [
          TextButton(
            onPressed: () => ctx.pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => ctx.pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (shouldSignOut == true) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final rolesAsync = ref.watch(effectiveUserRolesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // Section: Appearance
          const Text('Appearance', style: AppTextStyles.titleMedium),
          AppSpacing.gapH8,
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.brightness_auto_outlined),
                  title: const Text('System Default'),
                  subtitle: const Text('Follow system theme settings'),
                  trailing: themeMode == ThemeMode.system
                      ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                      : null,
                  onTap: () => ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(ThemeMode.system),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.light_mode_outlined),
                  title: const Text('Light Theme'),
                  trailing: themeMode == ThemeMode.light
                      ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                      : null,
                  onTap: () => ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(ThemeMode.light),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark Theme'),
                  trailing: themeMode == ThemeMode.dark
                      ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                      : null,
                  onTap: () => ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(ThemeMode.dark),
                ),
              ],
            ),
          ),
          AppSpacing.gapH24,

          // Section: Account & Permissions
          const Text('Account & Roles', style: AppTextStyles.titleMedium),
          AppSpacing.gapH8,
          Card(
            child: Padding(
              padding: AppSpacing.paddingMd,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  rolesAsync.when(
                    data: (rolesState) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Your Active Roles:', style: AppTextStyles.labelMedium),
                        AppSpacing.gapH8,
                        Text(
                          rolesState.roleNames.join(' • '),
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    loading: () => const Text('Loading roles...'),
                    error: (e, _) => Text('Error loading roles: $e'),
                  ),
                  const Divider(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: const Text('View & Edit Profile'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/profile'),
                  ),
                  if (rolesAsync.value?.canTrackAdoption ?? false) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.how_to_reg_outlined),
                      title: const Text('Class Adoption Dashboard'),
                      subtitle: const Text('Track logins & WhatsApp reminders'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/adoption'),
                    ),
                  ],
                  if (rolesAsync.value?.isAdmin ?? false) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.admin_panel_settings_outlined,
                        color: AppColors.danger,
                      ),
                      title: const Text(
                        'Admin Console',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                          'Users, structure, settings, releases'),
                      trailing: const Icon(Icons.chevron_right,
                          color: AppColors.danger),
                      onTap: () => context.go(AppRoutes.adminDashboard),
                    ),
                  ],
                  if (rolesAsync.value?.isCouncilMember ?? false) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.groups_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: const Text('Council Dashboard'),
                      subtitle: const Text('Approvals, departments, clubs'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go(AppRoutes.councilDashboard),
                    ),
                  ],
                  if (rolesAsync.value?.isDeptCouncilLead ?? false) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.business_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: const Text('DR Dashboard'),
                      subtitle: const Text('Appoint CRs, ACRs, TnP, Sports & post dept notices'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go(AppRoutes.drDashboard),
                    ),
                  ],
                  if (rolesAsync.value?.isCr ?? false) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.assignment_ind_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: const Text('CR Dashboard'),
                      subtitle: const Text('Class notices, schedules & student roster'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go(AppRoutes.crDashboard),
                    ),
                  ],
                ],
              ),
            ),
          ),
          AppSpacing.gapH24,

          // Section: About
          const Text('About', style: AppTextStyles.titleMedium),
          AppSpacing.gapH8,
          Card(
            child: Padding(
              padding: AppSpacing.paddingMd,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'College Buddy v1.0.0 (Phase 1)',
                    style: AppTextStyles.titleSmall,
                  ),
                  AppSpacing.gapH4,
                  Text(
                    'Built with ❤️ by ACM VNIT in collaboration with Student Council VNIT.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AppSpacing.gapH32,

          // Sign Out Button
          AppButton(
            label: 'Sign Out',
            variant: AppButtonVariant.secondary,
            icon: const Icon(Icons.logout, size: 18, color: AppColors.error),
            onPressed: () => _handleSignOut(context, ref),
          ),
        ],
      ),
    );
  }
}
