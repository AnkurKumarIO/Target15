import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/features/about/about_screen.dart';
import 'package:college_buddy/core/widgets/acm_credit.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/theme/theme_provider.dart';
import '../../../auth/presentation/widgets/sign_out_action.dart';
import '../../../feedback/presentation/screens/feedback_screens.dart';
import '../../../roles/presentation/role_provider.dart';
import '../../../notifications/presentation/push_coordinator.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final version = ref.watch(installedVersionProvider).valueOrNull;
    final rolesAsync = ref.watch(effectiveUserRolesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          const ReviewPushTile(),
          // Section: Appearance
          CampusHeader(
              icon: Icons.contrast_rounded,
              title: 'Appearance',
              subtitle: switch (themeMode) {
                ThemeMode.light => 'Light theme',
                ThemeMode.dark => 'Dark theme',
                ThemeMode.system => 'Following your device settings'
              }),
          AppSpacing.gapH8,
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.brightness_auto_outlined),
                  title: const Text('System Default'),
                  subtitle: const Text('Follow system theme settings'),
                  trailing: themeMode == ThemeMode.system
                      ? Icon(Icons.check_circle_rounded,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppColors.gold
                              : AppColors.bronze)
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
                      ? Icon(Icons.check_circle_rounded,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppColors.gold
                              : AppColors.bronze)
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
                      ? Icon(Icons.check_circle_rounded,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppColors.gold
                              : AppColors.bronze)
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
          const SectionTitle('Account & Roles'),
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
                        const Text('Your Active Roles:',
                            style: AppTextStyles.labelMedium),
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
                    error: (e, _) => InlineFailure(
                        message: AppErrorHandler.message(
                            e, 'We couldn’t load your roles.'),
                        onRetry: () =>
                            ref.invalidate(currentUserRolesProvider)),
                  ),
                  const Divider(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: const Text('View Profile'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(AppRoutes.profileView),
                  ),
                  if (rolesAsync.asData?.value.canTrackAdoption ?? false) ...[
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
                  if (rolesAsync.asData?.value.isAdmin ?? false) ...[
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
                      subtitle:
                          const Text('Users, structure, settings, releases'),
                      trailing: const Icon(Icons.chevron_right,
                          color: AppColors.danger),
                      onTap: () => context.go(AppRoutes.adminDashboard),
                    ),
                  ],
                  if (rolesAsync.asData?.value.isCouncilMember ?? false) ...[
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
                  if (rolesAsync.asData?.value.isDeptCouncilLead ?? false) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.business_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: const Text('DR Dashboard'),
                      subtitle: const Text(
                          'Appoint CRs, ACRs, TnP, Sports & post dept notices'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go(AppRoutes.drDashboard),
                    ),
                  ],
                  if (rolesAsync.asData?.value.isCr ?? false) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.assignment_ind_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: const Text('CR Dashboard'),
                      subtitle: const Text(
                          'Class notices, schedules & student roster'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go(AppRoutes.crDashboard),
                    ),
                  ],
                  if (rolesAsync.asData?.value.isStudentMentor ?? false) ...[
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.supervisor_account_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: const Text('Mentor Dashboard'),
                      subtitle: const Text(
                          'Manage mentees & publish mentorship updates'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go(AppRoutes.mentorDashboard),
                    ),
                  ],
                ],
              ),
            ),
          ),
          AppSpacing.gapH24,

          // Section: Feedback
          const SectionTitle('Feedback'),
          AppSpacing.gapH8,
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.star_outline_rounded),
                  title: const Text('Review App'),
                  subtitle:
                      const Text('Rate with 5 stars and an optional note'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => ReviewAppScreen.open(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.report_problem_outlined),
                  title: const Text('Report a Problem'),
                  subtitle:
                      const Text('Send an issue report to the admin team'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => ReportProblemScreen.open(context),
                ),
              ],
            ),
          ),
          AppSpacing.gapH24,

          // Section: About
          const SectionTitle('About'),
          AppSpacing.gapH8,
          Card(
            child: ListTile(
              leading: const AcmMark(size: 36),
              title: const Text('About College Buddy'),
              subtitle: Text(version == null || version.isEmpty
                  ? 'Developed by ACM VNIT'
                  : 'ACM VNIT · Version $version'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => AboutScreen.open(context),
            ),
          ),
          AppSpacing.gapH32,

          // Sign Out Button
          const SignOutButton(),
        ],
      ),
    );
  }
}
