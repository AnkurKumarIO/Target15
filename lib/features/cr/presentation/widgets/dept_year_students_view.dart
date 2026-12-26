import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_search_field.dart';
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
  int _filterIndex = 0; // 0=All, 1=Joined, 2=Pending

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
        message: AppErrorHandler.message(err, 'We couldn’t load this class.'),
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
            message: AppErrorHandler.message(
                err, 'We couldn’t load the student list.'),
            onRetry: () => ref.invalidate(crYearStudentsProvider),
          ),
          data: (students) {
            final sections = <String>{'All'};
            for (final s in students) {
              if (s.section != null && s.section!.isNotEmpty) {
                sections.add(s.section!);
              }
            }
            // Default to the CR's own section on first load
            if (_selectedSection == 'All' && cohort.section != null) {
              final own = cohort.section!.trim().toUpperCase();
              if (sections.contains(own)) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _selectedSection = own);
                });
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
              if (_filterIndex == 1 && !s.isOnboarded) return false;
              if (_filterIndex == 2 && s.isOnboarded) return false;
              if (q.isEmpty) return true;
              return (s.rollNo ?? '').toLowerCase().contains(q) ||
                  s.fullName.toLowerCase().contains(q) ||
                  s.email.toLowerCase().contains(q);
            }).toList();

            final pendingStudents = students
                .where((s) =>
                    (_selectedSection == 'All' ||
                        s.section == _selectedSection) &&
                    !s.isOnboarded)
                .toList();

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
                    hasFilter: q.isNotEmpty ||
                        _selectedSection != 'All' ||
                        _filterIndex != 0,
                  ),
                  AppSpacing.gapH12,

                  // ── WhatsApp nudge button ──────────────────────────────
                  if (pendingStudents.isNotEmpty)
                    _WhatsAppNudgeBanner(
                      pendingStudents: pendingStudents,
                      cohort: cohort,
                      selectedSection: _selectedSection,
                    ),
                  if (pendingStudents.isNotEmpty) AppSpacing.gapH12,

                  // ── Search ─────────────────────────────────────────────
                  AppSearchField(
                    controller: _searchCtrl,
                    hint: 'Search by roll no, name, or email',
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  AppSpacing.gapH12,

                  // ── Status filter ──────────────────────────────────────
                  Wrap(
                    spacing: 8,
                    children: [
                      _StatusChip(
                        label: 'All',
                        count: students
                            .where((s) =>
                                _selectedSection == 'All' ||
                                s.section == _selectedSection)
                            .length,
                        selected: _filterIndex == 0,
                        onTap: () => setState(() => _filterIndex = 0),
                      ),
                      _StatusChip(
                        label: 'Joined',
                        count: students
                            .where((s) =>
                                s.isOnboarded &&
                                (_selectedSection == 'All' ||
                                    s.section == _selectedSection))
                            .length,
                        selected: _filterIndex == 1,
                        onTap: () => setState(() => _filterIndex = 1),
                        activeColor: AppColors.adaptiveSuccess(brightness),
                      ),
                      _StatusChip(
                        label: 'Pending',
                        count: pendingStudents.length,
                        selected: _filterIndex == 2,
                        onTap: () => setState(() => _filterIndex = 2),
                        activeColor: AppColors.adaptiveWarning(brightness),
                      ),
                    ],
                  ),

                  // ── Section filter ─────────────────────────────────────
                  if (sections.length > 2) ...[
                    AppSpacing.gapH12,
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: sections.map((sec) {
                          final selected = _selectedSection == sec;
                          final label =
                              sec == 'All' ? 'All Sections' : 'Sec $sec';
                          return Padding(
                            padding:
                                const EdgeInsets.only(right: AppSpacing.xs),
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

                  // ── Student list ───────────────────────────────────────
                  if (filtered.isEmpty)
                    Padding(
                      padding: AppSpacing.paddingXl,
                      child: Center(
                        child: Text(
                          students.isEmpty
                              ? 'No students registered in ${cohort.displayLabel} yet.'
                              : 'No students match your filters.',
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
    return CampusHeader(
        icon: Icons.groups_outlined,
        title: cohort.displayLabel,
        subtitle: hasFilter
            ? 'Showing $filteredCount of $totalCount students (sorted by roll no)'
            : '$totalCount students in your department & year • Sorted by roll no',
        action: Text('$totalCount',
            style: AppTextStyles.titleLarge.copyWith(
                color: AppColors.accentInk(Theme.of(context).brightness))));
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
    final rollLabel = (student.rollNo != null && student.rollNo!.isNotEmpty)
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
                              color:
                                  AppColors.adaptiveTextSecondary(brightness),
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

// ── Status filter chip ────────────────────────────────────────────────────────

class _StatusChip extends StatelessWidget {
  const _StatusChip(
      {required this.label,
      required this.count,
      required this.selected,
      required this.onTap,
      this.activeColor});
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? activeColor;
  @override
  Widget build(BuildContext context) => ChoiceChip(
      selected: selected,
      showCheckmark: false,
      label: Text(label),
      avatar: FittedBox(
          child: Text('$count',
              style: AppTextStyles.bodySmall.copyWith(color: activeColor))),
      onSelected: (_) => onTap());
}

class _WhatsAppNudgeBanner extends StatelessWidget {
  const _WhatsAppNudgeBanner({
    required this.pendingStudents,
    required this.cohort,
    required this.selectedSection,
  });

  final List<CrStudentEntry> pendingStudents;
  final CrCohortInfo cohort;
  final String selectedSection;

  void _copyNudge(BuildContext context) {
    final sectionLabel = selectedSection == 'All'
        ? cohort.displayLabel
        : '${cohort.departmentCode ?? 'Class'} ${cohort.year}-$selectedSection';

    final emailList = pendingStudents
        .where((s) => s.email.isNotEmpty)
        .map((s) => s.email)
        .join(', ');

    final text = StringBuffer()
      ..writeln('📢 *College Buddy — Activation Reminder*')
      ..writeln('Class: *$sectionLabel*')
      ..writeln()
      ..writeln(
          '${pendingStudents.length} student${pendingStudents.length == 1 ? '' : 's'} '
          'still need${pendingStudents.length == 1 ? 's' : ''} to activate their account.')
      ..writeln()
      ..writeln(
          'Official announcements, lab updates, timetables, and assignment '
          'deadlines are posted on College Buddy — you\'ll miss them if you haven\'t joined.')
      ..writeln()
      ..writeln('👉 Sign up with your VNIT email:')
      ..writeln('https://vnit.ac.in/college-buddy')
      ..writeln();
    if (emailList.isNotEmpty) {
      text
        ..writeln('Pending accounts:')
        ..writeln(emailList)
        ..writeln();
    }
    text.writeln('Takes less than 2 minutes. 🙏');

    Clipboard.setData(ClipboardData(text: text.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content:
            Text('WhatsApp nudge copied — paste it into your class group.'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _copyPendingEmails(BuildContext context) {
    final emails = pendingStudents
        .where((s) => s.email.isNotEmpty)
        .map((s) => s.email)
        .join(', ');
    if (emails.isEmpty) return;
    Clipboard.setData(ClipboardData(text: emails));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            '${pendingStudents.length} email${pendingStudents.length == 1 ? '' : 's'} copied.'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final warningColor = AppColors.adaptiveWarning(brightness);
    return Container(
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: warningColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: warningColor.withValues(alpha: 0.3)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${pendingStudents.length} pending',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontWeight: FontWeight.w600)),
          Wrap(children: [
            Tooltip(
                message: 'Copy WhatsApp reminder',
                child: TextButton.icon(
                  icon: const Icon(Icons.message_outlined, size: 16),
                  label: const Text('Reminder'),
                  onPressed: () => _copyNudge(context),
                )),
            Tooltip(
                message: 'Copy pending emails',
                child: TextButton.icon(
                  icon: const Icon(Icons.copy_outlined, size: 16),
                  label: const Text('Emails'),
                  onPressed:
                      pendingStudents.any((student) => student.email.isNotEmpty)
                          ? () => _copyPendingEmails(context)
                          : null,
                )),
          ]),
        ],
      ),
    );
  }
}

/// Full-page route showing all students in the CR's department & year sorted by roll number.
class DeptYearStudentsScreen extends ConsumerWidget {
  const DeptYearStudentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohort = ref.watch(crCohortProvider).valueOrNull;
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
