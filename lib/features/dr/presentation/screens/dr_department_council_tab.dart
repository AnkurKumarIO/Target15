import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';
import '../widgets/add_dept_post_sheet.dart';
import '../widgets/member_appointment_row.dart';

/// Unified Department Council tab for the DR Dashboard.
/// Organizes CR/ACR (year-wise), ADR, TnP Secretary, Sports Secretary,
/// Technical Secretary, and any custom "Others" posts inside slidedown cards.
class DrDepartmentCouncilTab extends ConsumerWidget {
  const DrDepartmentCouncilTab({
    super.key,
    required this.scope,
  });

  final DrScopeInfo scope;

  bool _isGroupChecked(
    List<DrMemberAssignment> members,
    String groupKey,
    Map<String, bool> defaults,
  ) {
    if (members.isNotEmpty) {
      return members.any((m) => m.canPostDeptNotices);
    }
    return defaults[groupKey] ?? false;
  }

  Future<void> _toggleDeptNotices(
    BuildContext context,
    WidgetRef ref, {
    required String groupKey,
    required List<DrMemberAssignment> members,
    required bool enabled,
  }) async {
    try {
      await ref.read(drActionsProvider).setGroupDeptNoticePermission(
            groupKey: groupKey,
            members: members,
            enabled: enabled,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update permission: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(drRosterProvider);
    final defaults = ref.watch(drDeptNoticeDefaultsProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final primaryColor = theme.colorScheme.primary;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return rosterAsync.when(
      loading: () =>
          const LoadingView(message: 'Loading department council...'),
      error: (e, _) => ErrorView(
        message: 'Could not load department council: $e',
        onRetry: () => ref.invalidate(drRosterProvider),
      ),
      data: (roster) {
        final crAcrTotal = roster.totalClassRepsAssigned;
        final adrs = roster.adrs;
        final tnps = roster.tnpCoordinators;
        final sports = roster.sportsSecretaries;
        final techs = roster.technicalSecretaries;
        final customGroups = roster.customPostGroups;

        return RefreshIndicator(
          color: primaryColor,
          onRefresh: () async {
            ref.invalidate(drRosterProvider);
            ref.invalidate(drDeptStudentsStatsProvider);
          },
          child: ListView(
            padding: AppSpacing.screenPadding,
            children: [
              // Top header + Add Post button
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${scope.departmentCode} Department Council',
                          style: AppTextStyles.titleSmall.copyWith(
                            color: AppColors.adaptiveTextPrimary(brightness),
                          ),
                        ),
                        AppSpacing.gapH4,
                        Text(
                          'Manage CRs, ACRs, branch secretaries, or add custom council posts.',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapW12,
                  AppButton(
                    label: 'Add Post',
                    isFullWidth: false,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    onPressed: () => showAddDeptPostSheet(
                      context: context,
                      scope: scope,
                      roster: roster,
                    ),
                  ),
                ],
              ),
              AppSpacing.gapH16,

              // 1. CR / ACR slidedown (4 years inside)
              _CouncilSlidedownCard(
                icon: Icons.how_to_reg_outlined,
                accentColor: infoColor,
                title: 'CR / ACR',
                subtitle: 'Class & Assistant Class Reps across Years 1–4',
                count: crAcrTotal,
                child: Column(
                  children: [
                    for (var i = 0; i < DrRosterData.years.length; i++) ...[
                      if (i > 0) AppSpacing.gapH12,
                      _YearRepsCard(
                        scope: scope,
                        year: DrRosterData.years[i],
                        roster: roster,
                      ),
                    ],
                  ],
                ),
              ),
              AppSpacing.gapH12,

              // 2. TnP Secretary slidedown (flat, not year-wise)
              _CouncilSlidedownCard(
                icon: Icons.work_outline,
                accentColor: warningColor,
                title: 'TnP Secretary',
                subtitle: 'Can post in Academics -> TNP',
                count: tnps.length,
                deptNoticeChecked: _isGroupChecked(
                  tnps,
                  'post_tnp_rep',
                  defaults,
                ),
                onDeptNoticeChanged: (enabled) => _toggleDeptNotices(
                  context,
                  ref,
                  groupKey: 'post_tnp_rep',
                  members: tnps,
                  enabled: enabled,
                ),
                child: _FlatPostMembersList(
                  members: tnps,
                  postLabel: 'TnP Secretary',
                  accentColor: warningColor,
                  emptyMessage: 'No TnP Secretaries added yet.',
                  onRemove: (m) => confirmAndRemoveDeptMember(
                    context: context,
                    ref: ref,
                    assignment: m,
                    roleLabel: 'TnP Secretary',
                  ),
                ),
              ),
              AppSpacing.gapH12,

              // 3. Sports Secretary slidedown (flat, not year-wise)
              _CouncilSlidedownCard(
                icon: Icons.sports_outlined,
                accentColor: successColor,
                title: 'Sports Secretary',
                subtitle: 'Can post in Sports',
                count: sports.length,
                deptNoticeChecked: _isGroupChecked(
                  sports,
                  'post_sports_secretary',
                  defaults,
                ),
                onDeptNoticeChanged: (enabled) => _toggleDeptNotices(
                  context,
                  ref,
                  groupKey: 'post_sports_secretary',
                  members: sports,
                  enabled: enabled,
                ),
                child: _FlatPostMembersList(
                  members: sports,
                  postLabel: 'Sports Secretary',
                  accentColor: successColor,
                  emptyMessage: 'No Sports Secretaries added yet.',
                  onRemove: (m) => confirmAndRemoveDeptMember(
                    context: context,
                    ref: ref,
                    assignment: m,
                    roleLabel: 'Sports Secretary',
                  ),
                ),
              ),
              AppSpacing.gapH12,

              // 4. ADR slidedown (flat — leads always have Dept Notices rights)
              _CouncilSlidedownCard(
                icon: Icons.admin_panel_settings_outlined,
                accentColor: primaryColor,
                title: 'ADR',
                subtitle:
                    'Additional Department Representatives · Always can post Dept Notices',
                count: adrs.length,
                child: _FlatPostMembersList(
                  members: adrs,
                  postLabel: 'ADR',
                  accentColor: primaryColor,
                  emptyMessage: 'No ADRs added yet.',
                  onRemove: (m) => confirmAndRemoveDeptMember(
                    context: context,
                    ref: ref,
                    assignment: m,
                    roleLabel: 'ADR',
                  ),
                ),
              ),
              AppSpacing.gapH12,

              // 5. Technical Secretary slidedown (flat)
              _CouncilSlidedownCard(
                icon: Icons.memory_outlined,
                accentColor: infoColor,
                title: 'Technical Secretary',
                subtitle: 'Department technical leads & coordinators',
                count: techs.length,
                deptNoticeChecked: _isGroupChecked(
                  techs,
                  'post_technical_secretary',
                  defaults,
                ),
                onDeptNoticeChanged: (enabled) => _toggleDeptNotices(
                  context,
                  ref,
                  groupKey: 'post_technical_secretary',
                  members: techs,
                  enabled: enabled,
                ),
                child: _FlatPostMembersList(
                  members: techs,
                  postLabel: 'Technical Secretary',
                  accentColor: infoColor,
                  emptyMessage: 'No Technical Secretaries added yet.',
                  onRemove: (m) => confirmAndRemoveDeptMember(
                    context: context,
                    ref: ref,
                    assignment: m,
                    roleLabel: 'Technical Secretary',
                  ),
                ),
              ),

              // 6. Custom "Others" posts created by DR (case-insensitive grouped)
              for (final group in customGroups) ...[
                AppSpacing.gapH12,
                _CouncilSlidedownCard(
                  icon: Icons.badge_outlined,
                  accentColor: primaryColor,
                  title: group.displayLabel,
                  subtitle: 'Department council post',
                  count: group.members.length,
                  deptNoticeChecked: _isGroupChecked(
                    group.members,
                    'post_${group.postKey}',
                    defaults,
                  ),
                  onDeptNoticeChanged: (enabled) => _toggleDeptNotices(
                    context,
                    ref,
                    groupKey: 'post_${group.postKey}',
                    members: group.members,
                    enabled: enabled,
                  ),
                  child: _FlatPostMembersList(
                    members: group.members,
                    postLabel: group.displayLabel,
                    accentColor: primaryColor,
                    emptyMessage: 'No members added yet.',
                    onRemove: (m) => confirmAndRemoveDeptMember(
                      context: context,
                      ref: ref,
                      assignment: m,
                      roleLabel: group.displayLabel,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CouncilSlidedownCard extends StatelessWidget {
  const _CouncilSlidedownCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.count,
    this.deptNoticeChecked,
    this.onDeptNoticeChanged,
    required this.child,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final int count;
  final bool? deptNoticeChecked;
  final ValueChanged<bool>? onDeptNoticeChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Material(
      color: AppColors.adaptiveCard(brightness),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                0,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              leading: Container(
                padding: AppSpacing.paddingXs,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Icon(icon, size: 20, color: accentColor),
              ),
              title: Row(
                children: [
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
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusFull),
                    ),
                    child: Text(
                      '$count',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Text(
                subtitle,
                style: AppTextStyles.bodySmall.copyWith(color: textSecondary),
              ),
              children: [
                Divider(height: 1, color: borderColor),
                AppSpacing.gapH8,
                child,
              ],
            ),
          ),
          if (deptNoticeChecked != null && onDeptNoticeChanged != null) ...[
            Divider(height: 1, color: borderColor),
            InkWell(
              onTap: () => onDeptNoticeChanged!(!deptNoticeChecked!),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: Checkbox(
                        value: deptNoticeChecked,
                        onChanged: (v) => onDeptNoticeChanged!(v ?? false),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    AppSpacing.gapW8,
                    Expanded(
                      child: Text(
                        'Can post under Dept Notices',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _YearRepsCard extends ConsumerWidget {
  const _YearRepsCard({
    required this.scope,
    required this.year,
    required this.roster,
  });

  final DrScopeInfo scope;
  final int year;
  final DrRosterData roster;

  String _yearTitle(int y) {
    switch (y) {
      case 1:
        return '1st Year';
      case 2:
        return '2nd Year';
      case 3:
        return '3rd Year';
      case 4:
        return '4th Year';
      default:
        return 'Year $y';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);

    final classes = roster.classesForYear(year);
    final crs = roster.crsForYear(year);
    final acrs = roster.acrsForYear(year);
    final yearMembers = [...crs, ...acrs];
    final defaults = ref.watch(drDeptNoticeDefaultsProvider);
    final yearKey = 'cr_year_$year';
    final yearDeptNoticeChecked = yearMembers.isNotEmpty
        ? yearMembers.any((m) => m.canPostDeptNotices)
        : (defaults[yearKey] ?? false);

    final crSlotCount = crs.length > DrRosterData.maxCrPerYear
        ? crs.length
        : DrRosterData.maxCrPerYear;
    final acrSlotCount = acrs.length > DrRosterData.maxAcrPerYear
        ? acrs.length
        : DrRosterData.maxAcrPerYear;
    final filledTotal = crs.length + acrs.length;

    Future<void> toggleYearDeptNotice(bool enabled) async {
      try {
        await ref.read(drActionsProvider).setGroupDeptNoticePermission(
              groupKey: yearKey,
              members: yearMembers,
              enabled: enabled,
            );
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not update permission: $e'),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurfaceVariant(brightness)
            .withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        _yearTitle(year),
                        style: AppTextStyles.titleSmall.copyWith(
                          color: AppColors.adaptiveTextPrimary(brightness),
                        ),
                      ),
                      if (classes.isNotEmpty) ...[
                        AppSpacing.gapW8,
                        Flexible(
                          child: Text(
                            '(${classes.map((c) => 'Sec ${c.section}').join(', ')})',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.adaptiveTextMuted(brightness),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                  onTap: () => toggleYearDeptNotice(!yearDeptNoticeChecked),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: Checkbox(
                            key: ValueKey('year_dept_notice_cb_$year'),
                            value: yearDeptNoticeChecked,
                            onChanged: (v) =>
                                toggleYearDeptNotice(v ?? false),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Dept Notices',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.adaptiveTextSecondary(brightness),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AppSpacing.gapW8,
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius:
                        BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Text(
                    '$filledTotal / ${crSlotCount + acrSlotCount}',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: theme.colorScheme.primary,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < crSlotCount; i++) ...[
                  if (i > 0) AppSpacing.gapH8,
                  _buildSlot(
                    context: context,
                    ref: ref,
                    slotLabel: 'CR ${i + 1}',
                    roleLabel: '${_yearTitle(year)} CR ${i + 1}',
                    postOption: DrPostOption.cr,
                    accentColor: infoColor,
                    yearDeptNoticeChecked: yearDeptNoticeChecked,
                    assignment: i < crs.length ? crs[i] : null,
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Divider(height: 1, color: borderColor),
                ),
                for (var i = 0; i < acrSlotCount; i++) ...[
                  if (i > 0) AppSpacing.gapH8,
                  _buildSlot(
                    context: context,
                    ref: ref,
                    slotLabel: 'ACR ${i + 1}',
                    roleLabel: '${_yearTitle(year)} ACR ${i + 1}',
                    postOption: DrPostOption.acr,
                    accentColor: successColor,
                    yearDeptNoticeChecked: yearDeptNoticeChecked,
                    assignment: i < acrs.length ? acrs[i] : null,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlot({
    required BuildContext context,
    required WidgetRef ref,
    required String slotLabel,
    required String roleLabel,
    required DrPostOption postOption,
    required Color accentColor,
    required bool yearDeptNoticeChecked,
    required DrMemberAssignment? assignment,
  }) {
    return MemberAppointmentRow(
      slotLabel: slotLabel,
      accentColor: accentColor,
      assignment: assignment,
      onAppointOrChange: () => showAddDeptPostSheet(
        context: context,
        scope: scope,
        roster: roster,
        initialPost: postOption,
        initialYear: year,
        initialCanPostDeptNotices:
            assignment?.canPostDeptNotices ?? yearDeptNoticeChecked,
        replaceAssignment: assignment,
      ),
      onRemove: assignment == null
          ? null
          : () => confirmAndRemoveDeptMember(
                context: context,
                ref: ref,
                assignment: assignment,
                roleLabel: roleLabel,
              ),
    );
  }
}

class _FlatPostMembersList extends StatelessWidget {
  const _FlatPostMembersList({
    required this.members,
    required this.postLabel,
    required this.accentColor,
    required this.emptyMessage,
    required this.onRemove,
  });

  final List<DrMemberAssignment> members;
  final String postLabel;
  final Color accentColor;
  final String emptyMessage;
  final ValueChanged<DrMemberAssignment> onRemove;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    if (members.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        child: Text(
          emptyMessage,
          style: AppTextStyles.bodySmall.copyWith(
            color: textSecondary,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < members.length; i++) ...[
          if (i > 0) Divider(height: 1, color: borderColor),
          _FlatMemberTile(
            index: i + 1,
            member: members[i],
            accentColor: accentColor,
            textPrimary: textPrimary,
            textSecondary: textSecondary,
            dangerColor: AppColors.adaptiveDanger(brightness),
            surfaceVariant: AppColors.adaptiveSurfaceVariant(brightness),
            postLabel: postLabel,
            onRemove: () => onRemove(members[i]),
          ),
        ],
      ],
    );
  }
}

class _FlatMemberTile extends StatelessWidget {
  const _FlatMemberTile({
    required this.index,
    required this.member,
    required this.accentColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.dangerColor,
    required this.surfaceVariant,
    required this.postLabel,
    required this.onRemove,
  });

  final int index;
  final DrMemberAssignment member;
  final Color accentColor;
  final Color textPrimary;
  final Color textSecondary;
  final Color dangerColor;
  final Color surfaceVariant;
  final String postLabel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final yearTag = member.effectiveYear != null
        ? 'Y${member.effectiveYear}'
        : null;
    final secTag = (member.classSection != null &&
            member.classSection!.isNotEmpty)
        ? 'Sec ${member.classSection}'
        : null;
    final metaTag = [
      if (yearTag != null) yearTag,
      if (secTag != null) secTag,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
            ),
            child: Text(
              '$index',
              style: AppTextStyles.labelSmall.copyWith(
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
                    if (metaTag.isNotEmpty) ...[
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
                          metaTag,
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
          IconButton(
            icon: Icon(
              Icons.person_remove_outlined,
              size: 18,
              color: dangerColor,
            ),
            tooltip: 'Remove from $postLabel',
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
