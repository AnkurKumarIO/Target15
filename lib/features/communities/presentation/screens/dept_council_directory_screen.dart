import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/dr/data/dr_providers.dart';
import 'package:college_buddy/features/dr/data/dr_repository.dart';

/// Read-only Department Council directory opened when a student taps
/// "Department Council" under Academics -> Department.
///
/// Shows DR, ADR, and all non-CR department council positions (TnP, Sports,
/// Technical Secretary, custom posts), plus ONLY the student's same-year CRs
/// and ACRs — hiding CRs/ACRs from other years.
class DeptCouncilDirectoryScreen extends ConsumerWidget {
  const DeptCouncilDirectoryScreen({
    super.key,
    required this.departmentId,
    this.departmentCode,
    this.studentYear,
  });

  final String departmentId;
  final String? departmentCode;
  final int? studentYear;

  String _yearTitle(int year) {
    switch (year) {
      case 1:
        return '1st Year';
      case 2:
        return '2nd Year';
      case 3:
        return '3rd Year';
      case 4:
        return '4th Year';
      default:
        return 'Year $year';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(deptCouncilDirectoryProvider(departmentId));
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final primaryColor = AppColors.adaptivePrimary(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);

    final subtitleParts = <String>[
      if (departmentCode != null && departmentCode!.isNotEmpty) departmentCode!,
      if (studentYear != null) _yearTitle(studentYear!),
    ];

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Department Council',
              style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
            ),
            if (subtitleParts.isNotEmpty)
              Text(
                subtitleParts.join(' · '),
                style: AppTextStyles.labelSmall.copyWith(color: textSecondary),
              ),
          ],
        ),
      ),
      body: membersAsync.when(
        loading: () =>
            const LoadingView(message: 'Loading department council...'),
        error: (e, _) => ErrorView(
          message: AppErrorHandler.message(
              e, 'We couldn’t load the department council.'),
          onRetry: () =>
              ref.invalidate(deptCouncilDirectoryProvider(departmentId)),
        ),
        data: (members) {
          final drs = members
              .where((m) => canonicalDeptPostKey(m.post) == 'dr')
              .toList();
          final adrs = members
              .where((m) => canonicalDeptPostKey(m.post) == 'adr')
              .toList();

          // Only same-year CRs and ACRs are shown to the student.
          final sameYearReps = studentYear == null
              ? const <DrMemberAssignment>[]
              : members.where((m) {
                  final key = canonicalDeptPostKey(m.post);
                  return (key == 'cr' || key == 'acr') &&
                      m.effectiveYear == studentYear;
                }).toList()
            ..sort((a, b) {
              final ka = canonicalDeptPostKey(a.post);
              final kb = canonicalDeptPostKey(b.post);
              if (ka != kb) return ka == 'cr' ? -1 : 1;
              return a.fullName.compareTo(b.fullName);
            });

          // All other council positions (TnP, Sports, Tech, custom posts).
          final groupedOtherPosts = <String, List<DrMemberAssignment>>{};
          for (final m in members) {
            final key = canonicalDeptPostKey(m.post);
            if (key == 'dr' ||
                key == 'adr' ||
                key == 'cr' ||
                key == 'acr' ||
                key.isEmpty) {
              continue;
            }
            groupedOtherPosts
                .putIfAbsent(key, () => <DrMemberAssignment>[])
                .add(m);
          }

          const builtInOrder = [
            'tnp_rep',
            'sports_secretary',
            'technical_secretary',
          ];
          final customKeys = groupedOtherPosts.keys
              .where((k) => !builtInOrder.contains(k))
              .toList()
            ..sort(
              (a, b) => formatDeptPostLabel(groupedOtherPosts[a]!.first.post)
                  .toLowerCase()
                  .compareTo(
                    formatDeptPostLabel(groupedOtherPosts[b]!.first.post)
                        .toLowerCase(),
                  ),
            );
          final orderedOtherKeys = [
            for (final k in builtInOrder)
              if (groupedOtherPosts.containsKey(k)) k,
            ...customKeys,
          ];

          if (drs.isEmpty &&
              adrs.isEmpty &&
              sameYearReps.isEmpty &&
              orderedOtherKeys.isEmpty) {
            return const EmptyView(
              icon: Icons.groups_outlined,
              title: 'No Council Members Yet',
              subtitle:
                  'Department council positions will appear here once appointed.',
            );
          }

          return RefreshIndicator(
            color: theme.colorScheme.primary,
            onRefresh: () async =>
                ref.invalidate(deptCouncilDirectoryProvider(departmentId)),
            child: ListView(
              padding: AppSpacing.screenPadding,
              children: [
                CampusHeader(
                    icon: Icons.groups_outlined,
                    title: 'Council directory',
                    subtitle: studentYear == null
                        ? 'Department representatives and secretaries'
                        : 'Department representatives, secretaries and your year’s CRs and ACRs'),
                AppSpacing.gapH16,
                if (drs.isNotEmpty) ...[
                  _CouncilSectionCard(
                    title: 'DR',
                    icon: Icons.business_outlined,
                    accentColor: primaryColor,
                    members: drs,
                    showPostBadge: false,
                  ),
                  AppSpacing.gapH12,
                ],
                if (adrs.isNotEmpty) ...[
                  _CouncilSectionCard(
                    title: 'ADR',
                    icon: Icons.admin_panel_settings_outlined,
                    accentColor: primaryColor,
                    members: adrs,
                    showPostBadge: false,
                  ),
                  AppSpacing.gapH12,
                ],
                if (studentYear != null) ...[
                  _CouncilSectionCard(
                    title: '${_yearTitle(studentYear!)} CRs & ACRs',
                    icon: Icons.how_to_reg_outlined,
                    accentColor: infoColor,
                    members: sameYearReps,
                    showPostBadge: true,
                    emptyText:
                        'No CRs or ACRs appointed for ${_yearTitle(studentYear!)} yet.',
                  ),
                  AppSpacing.gapH12,
                ],
                for (final key in orderedOtherKeys) ...[
                  _CouncilSectionCard(
                    title: formatDeptPostLabel(
                      groupedOtherPosts[key]!.first.post,
                    ),
                    icon: key == 'tnp_rep'
                        ? Icons.work_outline
                        : key == 'sports_secretary'
                            ? Icons.sports_outlined
                            : key == 'technical_secretary'
                                ? Icons.memory_outlined
                                : Icons.badge_outlined,
                    accentColor: key == 'tnp_rep'
                        ? warningColor
                        : key == 'sports_secretary'
                            ? successColor
                            : primaryColor,
                    members: groupedOtherPosts[key]!,
                    showPostBadge: false,
                  ),
                  AppSpacing.gapH12,
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CouncilSectionCard extends StatelessWidget {
  const _CouncilSectionCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.members,
    required this.showPostBadge,
    this.emptyText,
  });

  final String title;
  final IconData icon;
  final Color accentColor;
  final List<DrMemberAssignment> members;
  final bool showPostBadge;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);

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
                  child: Icon(icon, size: 18, color: accentColor),
                ),
                AppSpacing.gapW12,
                Expanded(
                  child: Text(
                    title,
                    style:
                        AppTextStyles.titleSmall.copyWith(color: textPrimary),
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
          if (members.isEmpty)
            Padding(
              padding: AppSpacing.paddingMd,
              child: Text(
                emptyText ?? 'No members assigned yet.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            Padding(
              padding: AppSpacing.paddingSm,
              child: Column(
                children: [
                  for (var i = 0; i < members.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: borderColor),
                    _DirectoryMemberRow(
                      member: members[i],
                      accentColor: accentColor,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                      surfaceVariant: surfaceVariant,
                      showPostBadge: showPostBadge,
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

class _DirectoryMemberRow extends StatelessWidget {
  const _DirectoryMemberRow({
    required this.member,
    required this.accentColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.surfaceVariant,
    required this.showPostBadge,
  });

  final DrMemberAssignment member;
  final Color accentColor;
  final Color textPrimary;
  final Color textSecondary;
  final Color surfaceVariant;
  final bool showPostBadge;

  @override
  Widget build(BuildContext context) {
    final postLabel = formatDeptPostLabel(member.post);
    final secBadge =
        (member.classSection != null && member.classSection!.isNotEmpty)
            ? 'Sec ${member.classSection}'
            : null;
    final initial =
        member.fullName.isNotEmpty ? member.fullName[0].toUpperCase() : 'M';

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: accentColor.withValues(alpha: 0.14),
            child: Text(
              initial,
              style: AppTextStyles.labelMedium.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          AppSpacing.gapW12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.fullName,
                        style: AppTextStyles.titleSmall.copyWith(
                          color: textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (secBadge != null) ...[
                      AppSpacing.gapW8,
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceVariant,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusXs),
                        ),
                        child: Text(
                          secBadge,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: textSecondary,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  member.rollNo,
                  style: AppTextStyles.bodySmall.copyWith(color: textSecondary),
                ),
              ],
            ),
          ),
          if (showPostBadge) ...[
            AppSpacing.gapW8,
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
              ),
              child: Text(
                postLabel,
                style: AppTextStyles.labelSmall.copyWith(
                  color: accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
