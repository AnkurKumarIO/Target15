import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/dashboard_cards.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import '../../data/cr_providers.dart';

class CrOverviewTab extends ConsumerWidget {
  const CrOverviewTab({
    super.key,
    required this.onSwitchTab,
  });

  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManageSections = ref.watch(canManageSectionsProvider);
    final inbox = canManageSections
        ? ref.watch(crSectionInboxProvider).valueOrNull
        : null;
    final cohortAsync = ref.watch(crCohortProvider);
    final studentsAsync = ref.watch(crYearStudentsProvider);
    final cohort = cohortAsync.valueOrNull;
    final classId = cohort?.classId ?? 'cls-cse-3a';
    final postsAsync = ref.watch(classPostsProvider(classId));

    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final warningColor = AppColors.accentInk(brightness);

    final studentCountLabel = studentsAsync.when(
      data: (list) => cohort?.hasDeptAndYear == true ? '${list.length}' : '—',
      loading: () => '...',
      error: (_, __) => '—',
    );

    final postCountLabel = postsAsync.when(
      data: (list) => '${list.length}',
      loading: () => '...',
      error: (_, __) => '—',
    );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(crCohortProvider);
        ref.invalidate(crYearStudentsProvider);
        ref.invalidate(crSectionInboxProvider);
        ref.invalidate(classPostsProvider(classId));
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.screenPadding,
        children: [
          SectionTitle(cohort?.hasDeptAndYear == true
              ? cohort!.classDisplayLabel
              : 'Class overview'),
          if (cohort?.hasDeptAndYear != true) ...[
            AppSpacing.gapH8,
            const Text(
                'Complete your academic information in Profile to link your department and year.')
          ],
          AppSpacing.gapH16,
          // Key Metrics Row (clickable)
          IntrinsicHeight(
              child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: DashboardMetric(
                  icon: Icons.groups_rounded,
                  accentColor: infoColor,
                  value: studentCountLabel,
                  label: cohort?.hasDeptAndYear == true
                      ? cohort!.displayLabel
                      : 'Dept & Year Students',
                  subtitle: 'Students by roll number',
                  onTap: () => onSwitchTab(2),
                ),
              ),
              AppSpacing.gapW12,
              Expanded(
                child: DashboardMetric(
                  icon: Icons.campaign_rounded,
                  accentColor: warningColor,
                  value: postCountLabel,
                  label: 'Class notices',
                  subtitle: 'View announcements',
                  onTap: () => onSwitchTab(1),
                ),
              ),
            ],
          )),
          AppSpacing.gapH16,

          if (canManageSections) ...[
            DashboardAction(
              title: 'Sections',
              subtitle: inbox == null
                  ? 'Missing sections and correction requests'
                  : '${inbox.missing.length} missing · ${inbox.requests.length} requests',
              icon: Icons.rule_folder_outlined,
              accentColor: infoColor,
              onTap: () => context.push(AppRoutes.crSections),
            ),
            AppSpacing.gapH16,
          ],
          // Primary CTA: Post Class Announcement
          AppButton(
            label: 'Post announcement or schedule',
            icon: const Icon(Icons.post_add_rounded, size: 18),
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => ComposePostSheet(
                  groupType: GroupType.classGroup,
                  scopeId: cohort?.classId,
                ),
              );
            },
          ),
          AppSpacing.gapH16,
        ],
      ),
    );
  }
}
