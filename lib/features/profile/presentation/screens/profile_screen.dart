import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../../roles/presentation/role_provider.dart';
import '../profile_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final rolesAsync = ref.watch(currentUserRolesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Profile',
            onPressed: () {
              context.push('/onboarding');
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
                  backgroundColor: AppColors.primary,
                  child: Text(
                    initials,
                    style: AppTextStyles.displayMedium.copyWith(color: Colors.white),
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
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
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
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            name,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.primary,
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
                AppSpacing.gapH24,

                // Academic Details Card
                Card(
                  child: Padding(
                    padding: AppSpacing.paddingMd,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Academic Details', style: AppTextStyles.titleMedium),
                        const Divider(height: 24),
                        _buildInfoRow(
                          icon: Icons.badge_outlined,
                          label: 'Roll Number',
                          value: profile.rollNo ?? 'Not Set',
                        ),
                        AppSpacing.gapH12,
                        _buildInfoRow(
                          icon: Icons.account_balance_outlined,
                          label: 'Department',
                          value: profile.department?.name ??
                              profile.department?.code ??
                              'Not Set',
                        ),
                        AppSpacing.gapH12,
                        _buildInfoRow(
                          icon: Icons.school_outlined,
                          label: 'Year of Study',
                          value: profile.year != null ? '${profile.year} Year' : 'Not Set',
                        ),
                        AppSpacing.gapH12,
                        _buildInfoRow(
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
                  onPressed: () => context.push('/onboarding'),
                ),
              ],
            ),
          );
        },
        loading: () => const LoadingView(message: 'Loading profile...'),
        error: (e, _) => ErrorView(
          message: e.toString(),
          onRetry: () => ref.read(currentProfileProvider.notifier).loadProfile(),
        ),
      ),
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        AppSpacing.gapW12,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondaryLight),
              ),
              Text(
                value,
                style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
