import 'package:college_buddy/features/about/about_screen.dart';
import 'package:college_buddy/core/widgets/acm_credit.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/theme/theme_provider.dart';
import '../../../auth/presentation/widgets/sign_out_action.dart';
import '../../../feedback/presentation/screens/feedback_screens.dart';
import '../../../notifications/presentation/push_coordinator.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final version = ref.watch(installedVersionProvider).valueOrNull;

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
