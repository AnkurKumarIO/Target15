import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';
import '../widgets/member_appointment_row.dart';

/// Lets the DR appoint up to 2 CRs and 2 ACRs for each of the 4 academic years.
class DrClassRepsTab extends ConsumerWidget {
  const DrClassRepsTab({
    super.key,
    required this.scope,
  });

  final DrScopeInfo scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(drRosterProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    return rosterAsync.when(
      loading: () => const LoadingView(message: 'Loading year-wise CR & ACR slots...'),
      error: (e, _) => ErrorView(
        message: 'Could not load class reps: $e',
        onRetry: () => ref.invalidate(drRosterProvider),
      ),
      data: (roster) {
        return RefreshIndicator(
          color: theme.colorScheme.primary,
          onRefresh: () async => ref.invalidate(drRosterProvider),
          child: ListView.separated(
            padding: AppSpacing.screenPadding,
            itemCount: DrRosterData.years.length + 1,
            separatorBuilder: (_, __) => AppSpacing.gapH12,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Text(
                  'Appoint up to 2 Class Representatives (CR) and 2 Assistant Class Reps (ACR) for each year in ${scope.departmentCode}.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.adaptiveTextSecondary(brightness),
                  ),
                );
              }
              final year = DrRosterData.years[index - 1];
              return _YearRepsCard(
                scope: scope,
                year: year,
                roster: roster,
              );
            },
          ),
        );
      },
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
    final brightness = Theme.of(context).brightness;
    final theme = Theme.of(context);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final infoColor = AppColors.adaptiveInfo(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);

    final classes = roster.classesForYear(year);
    final crs = roster.crsForYear(year);
    final acrs = roster.acrsForYear(year);
    final allCrsInDept = roster.members.where((m) => m.post == 'cr').toList();
    final allAcrsInDept = roster.members.where((m) => m.post == 'acr').toList();
    final filledTotal = crs.length + acrs.length;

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
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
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
                  Text(
                    '(${classes.map((c) => 'Sec ${c.section}').join(', ')})',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.adaptiveTextMuted(brightness),
                    ),
                  ),
                ],
                const Spacer(),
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
                    '$filledTotal / ${DrRosterData.maxCrPerYear + DrRosterData.maxAcrPerYear}',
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
                for (var i = 0; i < DrRosterData.maxCrPerYear; i++) ...[
                  if (i > 0) AppSpacing.gapH8,
                  _buildSlot(
                    context: context,
                    ref: ref,
                    slotLabel: 'CR ${i + 1}',
                    roleLabel: '${_yearTitle(year)} CR ${i + 1}',
                    post: 'cr',
                    accentColor: infoColor,
                    assignment: i < crs.length ? crs[i] : null,
                    existingSamePost: allCrsInDept,
                    classes: classes,
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Divider(height: 1, color: borderColor),
                ),
                for (var i = 0; i < DrRosterData.maxAcrPerYear; i++) ...[
                  if (i > 0) AppSpacing.gapH8,
                  _buildSlot(
                    context: context,
                    ref: ref,
                    slotLabel: 'ACR ${i + 1}',
                    roleLabel: '${_yearTitle(year)} ACR ${i + 1}',
                    post: 'acr',
                    accentColor: successColor,
                    assignment: i < acrs.length ? acrs[i] : null,
                    existingSamePost: allAcrsInDept,
                    classes: classes,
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
    required String post,
    required Color accentColor,
    required DrMemberAssignment? assignment,
    required List<DrMemberAssignment> existingSamePost,
    required List<ClassModel> classes,
  }) {
    return MemberAppointmentRow(
      slotLabel: slotLabel,
      accentColor: accentColor,
      assignment: assignment,
      onAppointOrChange: () => pickAndAppointDeptMember(
        context: context,
        ref: ref,
        departmentId: scope.departmentId,
        post: post,
        roleLabel: roleLabel,
        existingSamePost: existingSamePost,
        classesForYear: classes,
        targetYear: year,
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
