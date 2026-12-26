import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/constants/campus_accent.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../../auth/presentation/widgets/sign_out_action.dart';
import '../../../council/presentation/widgets/sc_profile_helpers.dart';
import '../../../roles/presentation/role_provider.dart';
import '../profile_controller.dart';
import 'section_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({
    super.key,
    this.embeddedInShell = false,
  });

  final bool embeddedInShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(currentProfileProvider);
    final rolesAsync = ref.watch(effectiveUserRolesProvider);

    return Scaffold(
      appBar: embeddedInShell
          ? null
          : AppBar(
              title: const Text('My Profile'),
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

          final rolesState = rolesAsync.asData?.value;
          final isScProfile =
              !embeddedInShell && (rolesState?.isCouncilMember ?? false);
          final photoOverride =
              isScProfile ? ref.watch(scPhotoUrlOverrideProvider) : null;
          final scPhotoUrl = (photoOverride?.trim().isNotEmpty ?? false)
              ? photoOverride
              : rolesState?.scPhotoUrl;
          final hasScPhoto = scPhotoUrl != null && scPhotoUrl.trim().isNotEmpty;
          final scPost = rolesState?.scPost?.trim();

          return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(classesListProvider);
                ref.invalidate(mySectionRequestProvider);
                await ref.read(currentProfileProvider.notifier).loadProfile();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: AppSpacing.screenPadding,
                child: Column(
                  children: [
                    CampusBanner(
                        child: Row(children: [
                      if (isScProfile)
                        ScAvatar(
                          fullName: profile.fullName ?? 'U',
                          photoUrl: scPhotoUrl,
                          radius: 30,
                          showPendingDot: !hasScPhoto,
                        )
                      else
                        CircleAvatar(
                            radius: 30,
                            backgroundColor: AppColors.bannerGold(
                                Theme.of(context).brightness),
                            child: Text(initials,
                                style: AppTextStyles.titleLarge
                                    .copyWith(color: AppColors.primary))),
                      AppSpacing.gapW12,
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(profile.fullName ?? 'Campus Student',
                                style: AppTextStyles.titleLarge),
                            AppSpacing.gapH4,
                            Text(profile.email,
                                style: AppTextStyles.bodySmall
                                    .copyWith(color: Colors.white)),
                            if (isScProfile &&
                                scPost != null &&
                                scPost.isNotEmpty) ...[
                              AppSpacing.gapH4,
                              Text(
                                scPost,
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: AppColors.bannerGold(
                                      Theme.of(context).brightness),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ])),
                      if (isScProfile)
                        IconButton(
                          tooltip: hasScPhoto
                              ? 'Change SC photo'
                              : 'Upload SC photo',
                          icon: Icon(
                            hasScPhoto
                                ? Icons.photo_camera_outlined
                                : Icons.add_a_photo_outlined,
                            color: AppColors.bannerGold(
                                Theme.of(context).brightness),
                          ),
                          onPressed: () => uploadMyScPhoto(context, ref),
                        ),
                    ])),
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
                            final accentColor = CampusAccent.forRole(name)
                                .ink(Theme.of(context).brightness);
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusFull),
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
                    AppSpacing.gapH24,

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
                              value:
                                  profile.classModel?.displayName ?? 'Not Set',
                            ),
                          ],
                        ),
                      ),
                    ),
                    AppSpacing.gapH12,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 14,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.55),
                        ),
                        AppSpacing.gapW8,
                        Flexible(
                          child: Text(
                            'Profile details are locked after onboarding.',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (profile.isOnboarded && profile.hasValidSection)
                      SectionCorrection(profile: profile),
                    AppSpacing.gapH16,
                    const SignOutButton(),
                  ],
                ),
              ));
        },
        loading: () => const LoadingView(message: 'Loading profile...'),
        error: (e, _) => ErrorView(
          message: AppErrorHandler.message(e, 'We couldn’t load your profile.'),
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
