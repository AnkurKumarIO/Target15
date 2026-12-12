import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';

/// Full-page Department Student Statistics screen for the DR:
/// - Total student count in the department at the top
/// - Year-wise counts (1st, 2nd, 3rd, 4th year)
/// - Roll-number-sorted student directory (name, email, roll no) across all 4 years.
class DeptStudentStatisticsScreen extends ConsumerStatefulWidget {
  const DeptStudentStatisticsScreen({super.key});

  @override
  ConsumerState<DeptStudentStatisticsScreen> createState() =>
      _DeptStudentStatisticsScreenState();
}

class _DeptStudentStatisticsScreenState
    extends ConsumerState<DeptStudentStatisticsScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  int? _selectedYear; // null = All Years

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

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

  List<CrStudentEntry> _filterList(List<CrStudentEntry> items) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((s) {
      return (s.rollNo ?? '').toLowerCase().contains(q) ||
          s.fullName.toLowerCase().contains(q) ||
          s.email.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isStudentView = ref.watch(studentViewModeProvider);
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    final hasDrAccess =
        !isStudentView && (rolesState?.isDeptCouncilLead ?? false);
    if (rolesState != null && !hasDrAccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.mainPage);
      });
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final scopeAsync = ref.watch(drScopeProvider);
    final statsAsync = ref.watch(drDeptStudentsStatsProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    final deptCode = scopeAsync.value?.departmentCode ?? 'Department';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Department Student Statistics',
              style: AppTextStyles.titleMedium,
            ),
            Text(
              '$deptCode · Years 1–4 · Sorted by Roll No',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.adaptiveTextMuted(brightness),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh statistics',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(drDeptStudentsStatsProvider),
          ),
        ],
      ),
      body: scopeAsync.when(
        loading: () => const LoadingView(message: 'Loading department info...'),
        error: (e, _) => ErrorView(
          message: 'Could not load department: $e',
          onRetry: () => ref.invalidate(drScopeProvider),
        ),
        data: (scope) {
          if (scope == null) {
            return const EmptyView(
              icon: Icons.business_outlined,
              title: 'No department assigned',
              subtitle:
                  'Ask Student Council or Admin to assign you as DR for a department.',
            );
          }

          return statsAsync.when(
            loading: () =>
                const LoadingView(message: 'Loading student statistics...'),
            error: (e, _) => ErrorView(
              message: 'Could not load student statistics: $e',
              onRetry: () => ref.invalidate(drDeptStudentsStatsProvider),
            ),
            data: (stats) {
              final visibleYears = _selectedYear != null
                  ? [_selectedYear!]
                  : DrRosterData.years;

              final sectionsWidgets = <Widget>[];
              for (final yr in visibleYears) {
                final filtered = _filterList(stats.studentsForYear(yr));
                if (_searchQuery.trim().isNotEmpty && filtered.isEmpty) {
                  continue;
                }
                sectionsWidgets.add(
                  _YearSectionBlock(
                    title: '${_yearTitle(yr)} Students',
                    count: filtered.length,
                    totalInYear: stats.studentsForYear(yr).length,
                    students: filtered,
                  ),
                );
              }

              if (_selectedYear == null && stats.otherYearStudents.isNotEmpty) {
                final filteredOther = _filterList(stats.otherYearStudents);
                if (filteredOther.isNotEmpty) {
                  sectionsWidgets.add(
                    _YearSectionBlock(
                      title: 'Other / Unassigned Year',
                      count: filteredOther.length,
                      totalInYear: stats.otherYearStudents.length,
                      students: filteredOther,
                    ),
                  );
                }
              }

              return RefreshIndicator(
                color: theme.colorScheme.primary,
                onRefresh: () async {
                  ref.invalidate(drDeptStudentsStatsProvider);
                  await ref.read(drDeptStudentsStatsProvider.future);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: AppSpacing.screenPadding,
                  children: [
                    _TotalStudentsBanner(
                      deptName: scope.departmentName,
                      deptCode: scope.departmentCode,
                      totalCount: stats.totalCount,
                    ),
                    AppSpacing.gapH12,
                    _YearCountsGrid(
                      stats: stats,
                      selectedYear: _selectedYear,
                      yearTitle: _yearTitle,
                      onSelectYear: (yr) => setState(() {
                        _selectedYear = (_selectedYear == yr) ? null : yr;
                      }),
                    ),
                    AppSpacing.gapH12,
                    AppTextField(
                      controller: _searchCtrl,
                      hint: 'Search across years by roll no, name, or email',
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
                    AppSpacing.gapH12,
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          Padding(
                            padding:
                                const EdgeInsets.only(right: AppSpacing.xs),
                            child: ChoiceChip(
                              label: Text('All Years (${stats.totalCount})'),
                              selected: _selectedYear == null,
                              onSelected: (_) =>
                                  setState(() => _selectedYear = null),
                            ),
                          ),
                          ...DrRosterData.years.map((yr) {
                            final count = stats.studentsForYear(yr).length;
                            return Padding(
                              padding:
                                  const EdgeInsets.only(right: AppSpacing.xs),
                              child: ChoiceChip(
                                label: Text('${_yearTitle(yr)} ($count)'),
                                selected: _selectedYear == yr,
                                onSelected: (_) =>
                                    setState(() => _selectedYear = yr),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    AppSpacing.gapH16,
                    if (sectionsWidgets.isEmpty)
                      Padding(
                        padding: AppSpacing.paddingXl,
                        child: Center(
                          child: Text(
                            'No students match "$_searchQuery".',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.adaptiveTextMuted(brightness),
                            ),
                          ),
                        ),
                      )
                    else
                      ...sectionsWidgets,
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _TotalStudentsBanner extends StatelessWidget {
  const _TotalStudentsBanner({
    required this.deptName,
    required this.deptCode,
    required this.totalCount,
  });

  final String deptName;
  final String deptCode;
  final int totalCount;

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
            child: Icon(Icons.groups_rounded, color: infoColor, size: 26),
          ),
          AppSpacing.gapW12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total Students in $deptCode',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.adaptiveTextPrimary(brightness),
                  ),
                ),
                AppSpacing.gapH4,
                Text(
                  deptName,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.adaptiveTextSecondary(brightness),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: infoColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            ),
            child: Text(
              '$totalCount',
              style: AppTextStyles.titleLarge.copyWith(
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

class _YearCountsGrid extends StatelessWidget {
  const _YearCountsGrid({
    required this.stats,
    required this.selectedYear,
    required this.yearTitle,
    required this.onSelectYear,
  });

  final DrDeptStudentsStats stats;
  final int? selectedYear;
  final String Function(int) yearTitle;
  final ValueChanged<int> onSelectYear;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    return Row(
      children: DrRosterData.years.map((yr) {
        final count = stats.studentsForYear(yr).length;
        final isSelected = selectedYear == yr;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: yr < 4 ? AppSpacing.xs : 0),
            child: Material(
              color: isSelected
                  ? infoColor.withValues(alpha: 0.12)
                  : AppColors.adaptiveCard(brightness),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              child: InkWell(
                onTap: () => onSelectYear(yr),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: Border.all(
                      color: isSelected ? infoColor : borderColor,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '$count',
                        style: AppTextStyles.titleMedium.copyWith(
                          color: isSelected
                              ? infoColor
                              : AppColors.adaptiveTextPrimary(brightness),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AppSpacing.gapH4,
                      Text(
                        yearTitle(yr),
                        style: AppTextStyles.labelSmall.copyWith(
                          color: isSelected
                              ? infoColor
                              : AppColors.adaptiveTextSecondary(brightness),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _YearSectionBlock extends StatelessWidget {
  const _YearSectionBlock({
    required this.title,
    required this.count,
    required this.totalInYear,
    required this.students,
  });

  final String title;
  final int count;
  final int totalInYear;
  final List<CrStudentEntry> students;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Row(
            children: [
              Text(
                title,
                style: AppTextStyles.titleSmall.copyWith(
                  color: AppColors.adaptiveTextPrimary(brightness),
                ),
              ),
              AppSpacing.gapW8,
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: infoColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                ),
                child: Text(
                  count == totalInYear ? '$count' : '$count / $totalInYear',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: infoColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (students.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Card(
              child: Padding(
                padding: AppSpacing.paddingMd,
                child: Center(
                  child: Text(
                    'No students registered in $title yet.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.adaptiveTextMuted(brightness),
                    ),
                  ),
                ),
              ),
            ),
          )
        else ...[
          ...List.generate(
            students.length,
            (index) => _DeptStudentRowTile(
              index: index + 1,
              student: students[index],
            ),
          ),
          AppSpacing.gapH12,
        ],
      ],
    );
  }
}

class _DeptStudentRowTile extends StatelessWidget {
  const _DeptStudentRowTile({
    required this.index,
    required this.student,
  });

  final int index;
  final CrStudentEntry student;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final rollLabel =
        (student.rollNo != null && student.rollNo!.isNotEmpty)
            ? student.rollNo!
            : 'No Roll No';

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
