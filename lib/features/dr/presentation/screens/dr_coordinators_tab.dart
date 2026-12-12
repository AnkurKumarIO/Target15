import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';
import '../widgets/member_appointment_row.dart';

/// Lets the DR appoint 3 TnP Coordinators and 2 Sports Secretaries for their branch.
class DrCoordinatorsTab extends ConsumerWidget {
  const DrCoordinatorsTab({
    super.key,
    required this.scope,
  });

  final DrScopeInfo scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterAsync = ref.watch(drRosterProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final warningColor = AppColors.adaptiveWarning(brightness);
    final successColor = AppColors.adaptiveSuccess(brightness);

    return rosterAsync.when(
      loading: () => const LoadingView(message: 'Loading branch coordinators...'),
      error: (e, _) => ErrorView(
        message: 'Could not load coordinators: $e',
        onRetry: () => ref.invalidate(drRosterProvider),
      ),
      data: (roster) {
        final tnpList = roster.tnpCoordinators;
        final sportsList = roster.sportsSecretaries;

        return RefreshIndicator(
          color: theme.colorScheme.primary,
          onRefresh: () async => ref.invalidate(drRosterProvider),
          child: ListView(
            padding: AppSpacing.screenPadding,
            children: [
              _RoleGroupCard(
                title: 'TnP Coordinators',
                subtitle:
                    'Up to ${DrRosterData.maxTnpCoordinators} coordinators for ${scope.departmentCode} · Can post in Academics -> TNP',
                countLabel:
                    '${tnpList.length} / ${DrRosterData.maxTnpCoordinators}',
                accentColor: warningColor,
                maxSlots: DrRosterData.maxTnpCoordinators,
                slotPrefix: 'TnP',
                roleLabel: 'TnP Coordinator',
                post: 'tnp_rep',
                departmentId: scope.departmentId,
                assignments: tnpList,
              ),
              AppSpacing.gapH16,
              _RoleGroupCard(
                title: 'Sports Secretaries',
                subtitle:
                    'Up to ${DrRosterData.maxSportsSecretaries} secretaries for ${scope.departmentCode} · Can post in Sports & Intramurals',
                countLabel:
                    '${sportsList.length} / ${DrRosterData.maxSportsSecretaries}',
                accentColor: successColor,
                maxSlots: DrRosterData.maxSportsSecretaries,
                slotPrefix: 'Sports',
                roleLabel: 'Sports Secretary',
                post: 'sports_secretary',
                departmentId: scope.departmentId,
                assignments: sportsList,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RoleGroupCard extends ConsumerWidget {
  const _RoleGroupCard({
    required this.title,
    required this.subtitle,
    required this.countLabel,
    required this.accentColor,
    required this.maxSlots,
    required this.slotPrefix,
    required this.roleLabel,
    required this.post,
    required this.departmentId,
    required this.assignments,
  });

  final String title;
  final String subtitle;
  final String countLabel;
  final Color accentColor;
  final int maxSlots;
  final String slotPrefix;
  final String roleLabel;
  final String post;
  final String departmentId;
  final List<DrMemberAssignment> assignments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);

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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.titleSmall.copyWith(
                          color: AppColors.adaptiveTextPrimary(brightness),
                        ),
                      ),
                      AppSpacing.gapH4,
                      Text(
                        subtitle,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.adaptiveTextMuted(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.gapW8,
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
                    countLabel,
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
              children: List.generate(maxSlots, (i) {
                final existing = i < assignments.length ? assignments[i] : null;
                final slotLabel = '$slotPrefix ${i + 1}';
                return Padding(
                  padding: EdgeInsets.only(top: i > 0 ? AppSpacing.xs : 0),
                  child: MemberAppointmentRow(
                    slotLabel: slotLabel,
                    accentColor: accentColor,
                    assignment: existing,
                    onAppointOrChange: () => pickAndAppointDeptMember(
                      context: context,
                      ref: ref,
                      departmentId: departmentId,
                      post: post,
                      roleLabel: '$roleLabel ${i + 1}',
                      existingSamePost: assignments,
                      replaceAssignment: existing,
                    ),
                    onRemove: existing == null
                        ? null
                        : () => confirmAndRemoveDeptMember(
                              context: context,
                              ref: ref,
                              assignment: existing,
                              roleLabel: '$roleLabel ${i + 1}',
                            ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
