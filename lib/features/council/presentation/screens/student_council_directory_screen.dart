import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/council_providers.dart';
import '../../data/council_repository.dart';
import '../widgets/sc_profile_helpers.dart';

/// Read-only hierarchical directory of the Student Council opened by normal
/// students from the hamburger drawer menu.
class StudentCouncilDirectoryScreen extends ConsumerWidget {
  const StudentCouncilDirectoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(scMembersProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final primaryColor = AppColors.adaptivePrimary(brightness);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          'Student Council',
          style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
        ),
      ),
      body: membersAsync.when(
        loading: () => const LoadingView(message: 'Loading Student Council...'),
        error: (e, _) => ErrorView(
          message: AppErrorHandler.message(
              e, 'The Student Council directory is unavailable.'),
          onRetry: () => ref.invalidate(scMembersProvider),
        ),
        data: (rawMembers) {
          final sorted = List<ScMemberAssignment>.from(rawMembers)
            ..sort(compareScMembersByHierarchy);

          if (sorted.isEmpty) {
            return const EmptyView(
              icon: Icons.account_balance_outlined,
              title: 'No Council Members Yet',
              subtitle:
                  'Student Council members and their posts will appear here once appointed.',
            );
          }

          final heads =
              sorted.where((m) => isHeadTierScPost(m.portfolio)).toList();
          final otherMembers =
              sorted.where((m) => !isHeadTierScPost(m.portfolio)).toList();

          // Group remaining members by their normalized Post label while
          // preserving hierarchical rank order.
          final groupedPosts = <String, List<ScMemberAssignment>>{};
          for (final member in otherMembers) {
            final label = (member.portfolio?.trim().isNotEmpty ?? false)
                ? member.portfolio!.trim()
                : 'Council Member';
            final key = label.toLowerCase();
            groupedPosts.putIfAbsent(key, () => <ScMemberAssignment>[]).add(
                  member,
                );
          }

          return RefreshIndicator(
            color: primaryColor,
            onRefresh: () async => ref.invalidate(scMembersProvider),
            child: ListView(
              padding: AppSpacing.screenPadding,
              children: [
                CampusHeader(
                  icon: Icons.account_balance_outlined,
                  title: 'Student Council',
                  subtitle:
                      '${sorted.length} ${sorted.length == 1 ? 'member' : 'members'} · Leadership & office bearers',
                ),
                AppSpacing.gapH16,
                if (heads.isNotEmpty) ...[
                  _TierHeader(
                    label: 'General Secretaries',
                    icon: Icons.workspace_premium_outlined,
                    accentColor: AppColors.accentInk(brightness),
                  ),
                  AppSpacing.gapH12,
                  for (var i = 0; i < heads.length; i++) ...[
                    _HeadHierarchyCard(member: heads[i]),
                    if (i < heads.length - 1) AppSpacing.gapH12,
                  ],
                  if (groupedPosts.isNotEmpty) const _HierarchyConnector(),
                ],
                if (groupedPosts.isNotEmpty) ...[
                  _TierHeader(
                    label: 'Secretaries & Office Bearers',
                    icon: Icons.groups_outlined,
                    accentColor: primaryColor,
                  ),
                  AppSpacing.gapH12,
                  for (final entry in groupedPosts.entries) ...[
                    _PostGroupCard(
                      postTitle:
                          (entry.value.first.portfolio?.trim().isNotEmpty ??
                                  false)
                              ? entry.value.first.portfolio!.trim()
                              : 'Council Member',
                      members: entry.value,
                    ),
                    AppSpacing.gapH12,
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TierHeader extends StatelessWidget {
  const _TierHeader({
    required this.label,
    required this.icon,
    required this.accentColor,
  });

  final String label;
  final IconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textPrimary =
        AppColors.adaptiveTextPrimary(Theme.of(context).brightness);
    return Row(
      children: [
        Icon(icon, size: 17, color: accentColor),
        AppSpacing.gapW8,
        Text(
          label,
          style: AppTextStyles.titleSmall.copyWith(
            color: textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _HierarchyConnector extends StatelessWidget {
  const _HierarchyConnector();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final lineColor = AppColors.adaptiveBorder(brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Column(
          children: [
            Container(width: 2, height: 14, color: lineColor),
            Icon(Icons.keyboard_arrow_down, size: 18, color: lineColor),
          ],
        ),
      ),
    );
  }
}

class _HeadHierarchyCard extends StatelessWidget {
  const _HeadHierarchyCard({required this.member});

  final ScMemberAssignment member;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final cardColor = AppColors.adaptiveCard(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final accentGold = AppColors.accentInk(brightness);
    final postLabel = (member.portfolio?.trim().isNotEmpty ?? false)
        ? member.portfolio!.trim()
        : 'General Secretary';

    final subParts = <String>[
      if (member.departmentCode != null && member.departmentCode!.isNotEmpty)
        member.departmentCode!,
      if (member.year != null) 'Year ${member.year}',
      if (member.rollNo.isNotEmpty && member.rollNo != '—') member.rollNo,
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: accentGold.withValues(alpha: 0.55),
          width: 1.4,
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: member.hasPhoto
                ? () => showImageLightbox(context, [member.photoUrl!])
                : null,
            child: ScAvatar(
              fullName: member.fullName,
              photoUrl: member.photoUrl,
              radius: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accentGold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                    border: Border.all(
                      color: accentGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    postLabel,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: accentGold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  member.fullName,
                  style: AppTextStyles.titleMedium.copyWith(
                    color: textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subParts.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subParts.join(' · '),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: textSecondary,
                    ),
                  ),
                ],
                if (member.email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    member.email,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PostGroupCard extends StatelessWidget {
  const _PostGroupCard({
    required this.postTitle,
    required this.members,
  });

  final String postTitle;
  final List<ScMemberAssignment> members;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final accentColor = AppColors.adaptivePrimary(brightness);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.adaptiveCard(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  padding: AppSpacing.paddingXs,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                  child: Icon(
                    Icons.badge_outlined,
                    size: 16,
                    color: accentColor,
                  ),
                ),
                AppSpacing.gapW12,
                Expanded(
                  child: Text(
                    postTitle,
                    style: AppTextStyles.titleSmall.copyWith(
                      color: textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Text(
                    '${members.length}',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: borderColor),
          Padding(
            padding: AppSpacing.paddingSm,
            child: Column(
              children: [
                for (var i = 0; i < members.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: borderColor),
                  _MemberDirectoryRow(
                    member: members[i],
                    textPrimary: textPrimary,
                    textSecondary: textSecondary,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberDirectoryRow extends StatelessWidget {
  const _MemberDirectoryRow({
    required this.member,
    required this.textPrimary,
    required this.textSecondary,
  });

  final ScMemberAssignment member;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    final subParts = <String>[
      if (member.departmentCode != null && member.departmentCode!.isNotEmpty)
        member.departmentCode!,
      if (member.year != null) 'Year ${member.year}',
      if (member.rollNo.isNotEmpty && member.rollNo != '—') member.rollNo,
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: member.hasPhoto
                ? () => showImageLightbox(context, [member.photoUrl!])
                : null,
            child: ScAvatar(
              fullName: member.fullName,
              photoUrl: member.photoUrl,
              radius: 24,
            ),
          ),
          AppSpacing.gapW12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.fullName,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subParts.isNotEmpty)
                  Text(
                    subParts.join(' · '),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: textSecondary,
                    ),
                  ),
                if (member.email.isNotEmpty)
                  Text(
                    member.email,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
