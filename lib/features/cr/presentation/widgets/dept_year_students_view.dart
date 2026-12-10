import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/cr_providers.dart';
import '../../data/cr_repository.dart';

/// Reusable body showing every student in the CR's department & same year,
/// naturally sorted by roll number (`BT25CSE001`, `BT25CSE002`, ...).
class DeptYearStudentsBody extends ConsumerStatefulWidget {
  const DeptYearStudentsBody({super.key});

  @override
  ConsumerState<DeptYearStudentsBody> createState() =>
      _DeptYearStudentsBodyState();
}

class _DeptYearStudentsBodyState extends ConsumerState<DeptYearStudentsBody> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedSection = 'All';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cohortAsync = ref.watch(crCohortProvider);
    final studentsAsync = ref.watch(crYearStudentsProvider);
    final brightness = Theme.of(context).brightness;

    return cohortAsync.when(
      loading: () => const LoadingView(message: 'Loading department info...'),
      error: (err, _) => ErrorView(
        message: 'Could not load cohort details: $err',
        onRetry: () {
          ref.invalidate(crCohortProvider);
          ref.invalidate(crYearStudentsProvider);
        },
      ),
      data: (cohort) {
        if (!cohort.hasDeptAndYear) {
          return const EmptyView(
            icon: Icons.school_outlined,
            title: 'Department & Year not set',
            subtitle:
                'Update your Academic Info in Profile (or ask Admin to assign your class) to view the students in your department and year.',
          );
        }

        return studentsAsync.when(
          loading: () => const LoadingView(message: 'Loading student list...'),
          error: (err, _) => ErrorView(
            message: 'Could not load students: $err',
            onRetry: () => ref.invalidate(crYearStudentsProvider),
          ),
          data: (students) {
            final sections = <String>{'All'};
            for (final s in students) {
              if (s.section != null && s.section!.isNotEmpty) {
                sections.add(s.section!);
              }
            }
            if (!sections.contains(_selectedSection)) {
              _selectedSection = 'All';
            }

            final q = _searchQuery.trim().toLowerCase();
            final filtered = students.where((s) {
              if (_selectedSection != 'All' && s.section != _selectedSection) {
                return false;
              }
              if (q.isEmpty) return true;
              return (s.rollNo ?? '').toLowerCase().contains(q) ||
                  s.fullName.toLowerCase().contains(q) ||
                  s.email.toLowerCase().contains(q);
            }).toList();

            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(crCohortProvider);
                ref.invalidate(crYearStudentsProvider);
                await ref.read(crYearStudentsProvider.future);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: AppSpacing.screenPadding,
                children: [
                  _SummaryHeader(
                    cohort: cohort,
                    totalCount: students.length,
                    filteredCount: filtered.length,
                    hasFilter: q.isNotEmpty || _selectedSection != 'All',
                  ),
                  AppSpacing.gapH12,
                  AppTextField(
                    controller: _searchCtrl,
                    hint: 'Search by roll no, name, or email',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  if (sections.length > 2) ...[
                    AppSpacing.gapH12,
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: sections.map((sec) {
                          final selected = _selectedSection == sec;
                          final label = sec == 'All' ? 'All Sections' : 'Sec $sec';
                          return Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.xs),
                            child: ChoiceChip(
                              label: Text(label),
                              selected: selected,
                              onSelected: (_) =>
                                  setState(() => _selectedSection = sec),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                  AppSpacing.gapH12,
                  if (filtered.isEmpty)
                    Padding(
                      padding: AppSpacing.paddingXl,
                      child: Center(
                        child: Text(
                          students.isEmpty
                              ? 'No students registered in ${cohort.displayLabel} yet.'
                              : 'No students match "$_searchQuery".',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.adaptiveTextMuted(brightness),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    ...List.generate(
                      filtered.length,
                      (index) => _StudentRowTile(
                        index: index + 1,
                        student: filtered[index],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({
    required this.cohort,
    required this.totalCount,
    required this.filteredCount,
    required this.hasFilter,
  });

  final CrCohortInfo cohort;
  final int totalCount;
  final int filteredCount;
  final bool hasFilter;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);

    return Container(
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        color: AppColors.adaptiveCard(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.adaptiveBorder(brightness)),
      ),
      child: Row(
        children: [
          Container(
            padding: AppSpacing.paddingSm,
            decoration: BoxDecoration(
              color: infoColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(Icons.groups_rounded, color: infoColor, size: 22),
          ),
          AppSpacing.gapW12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cohort.displayLabel,
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.adaptiveTextPrimary(brightness),
                  ),
                ),
                AppSpacing.gapH4,
                Text(
                  hasFilter
                      ? 'Showing $filteredCount of $totalCount students (sorted by roll no)'
                      : '$totalCount students in your department & year • Sorted by roll no',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.adaptiveTextMuted(brightness),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: infoColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            ),
            child: Text(
              '$totalCount',
              style: AppTextStyles.titleMedium.copyWith(
                color: infoColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentRowTile extends StatelessWidget {
  const _StudentRowTile({
    required this.index,
    required this.student,
  });

  final int index;
  final CrStudentEntry student;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final rollLabel =
        (student.rollNo != null && student.rollNo!.isNotEmpty)
            ? student.rollNo!
            : 'No Roll No';
    final infoColor = AppColors.adaptiveInfo(brightness);

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Padding(
        padding: AppSpacing.paddingSm,
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text(
                '$index',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.adaptiveTextMuted(brightness),
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            AppSpacing.gapW8,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: infoColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusXs,
                          ),
                        ),
                        child: Text(
                          rollLabel,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: infoColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (student.section != null &&
                          student.section!.isNotEmpty) ...[
                        AppSpacing.gapW8,
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.adaptiveSurfaceVariant(brightness),
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusXs,
                            ),
                          ),
                          child: Text(
                            'Sec ${student.section}',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.adaptiveTextSecondary(brightness),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  AppSpacing.gapH4,
                  Text(
                    student.fullName,
                    style: AppTextStyles.titleSmall.copyWith(
                      color: AppColors.adaptiveTextPrimary(brightness),
                    ),
                  ),
                  if (student.email.isNotEmpty)
                    Text(
                      student.email,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.adaptiveTextSecondary(brightness),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (student.email.isNotEmpty)
              IconButton(
                tooltip: 'Copy email',
                icon: Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: AppColors.adaptiveTextMuted(brightness),
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: student.email));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Copied ${student.email}'),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-page route showing all students in the CR's department & year sorted by roll number.
class DeptYearStudentsScreen extends ConsumerWidget {
  const DeptYearStudentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohort = ref.watch(crCohortProvider).value;
    final subtitle = cohort?.hasDeptAndYear == true
        ? '${cohort!.displayLabel} • Sorted by Roll No'
        : 'Department & Year Roster';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Department Students', style: AppTextStyles.titleLarge),
            Text(
              subtitle,
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.adaptiveTextMuted(
                  Theme.of(context).brightness,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh list',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.invalidate(crCohortProvider);
              ref.invalidate(crYearStudentsProvider);
            },
          ),
        ],
      ),
      body: const DeptYearStudentsBody(),
    );
  }
}
