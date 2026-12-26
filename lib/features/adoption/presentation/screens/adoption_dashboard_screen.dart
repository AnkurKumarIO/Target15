import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../../domain/class_adoption_model.dart';
import '../adoption_controller.dart';

class AdoptionDashboardScreen extends ConsumerStatefulWidget {
  const AdoptionDashboardScreen({super.key});

  @override
  ConsumerState<AdoptionDashboardScreen> createState() =>
      _AdoptionDashboardScreenState();
}

class _AdoptionDashboardScreenState
    extends ConsumerState<AdoptionDashboardScreen> {
  String _searchQuery = '';
  int _filterIndex = 0; // 0 = All, 1 = Onboarded, 2 = Pending

  void _copyWhatsAppReminder(ClassAdoptionSummary summary) {
    final text = StringBuffer()
      ..writeln('📢 *VNIT College Buddy – Class Update*')
      ..writeln('Class: *${summary.className}*')
      ..writeln('${summary.totalRegistered} students have registered so far.')
      ..writeln('${summary.joinedThisWeek} joined in the last 7 days.')
      ..writeln()
      ..writeln(
          'Official CR announcements, lab updates, and timetable changes are published on College Buddy.')
      ..writeln()
      ..writeln('👉 Download & Login with your college email:')
      ..write('https://vnit.ac.in/college-buddy');

    Clipboard.setData(ClipboardData(text: text.toString()));

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('WhatsApp reminder copied to clipboard! Ready to paste.'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roles = ref.watch(effectiveUserRolesProvider).valueOrNull;
    final isCouncilOrAdmin =
        roles?.isAdmin == true || roles?.isCouncilMember == true;
    final allClassesAsync = isCouncilOrAdmin
        ? ref.watch(allClassesSummaryProvider)
        : const AsyncData<List<ClassAdoptionSummary>>([]);
    final selected = ref.watch(selectedClassIdProvider);
    final classes = allClassesAsync.valueOrNull ?? [];
    final selectedClassId =
        isCouncilOrAdmin && !classes.any((c) => c.classId == selected)
            ? classes.firstOrNull?.classId
            : selected;
    if (selectedClassId == null || allClassesAsync.hasError) {
      return Scaffold(
          appBar: AppBar(title: const Text('Class registration')),
          body: allClassesAsync.isLoading
              ? const LoadingView()
              : allClassesAsync.hasError
                  ? ErrorView(
                      message: AppErrorHandler.message(allClassesAsync.error,
                          'We couldn’t load the class list.'),
                      onRetry: () => ref.invalidate(allClassesSummaryProvider))
                  : const Center(child: Text('No class is available.')));
    }
    final summaryAsync =
        ref.watch(classAdoptionSummaryProvider(selectedClassId));
    final rosterAsync = ref.watch(classRosterProvider(selectedClassId));
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text('Class Adoption Roster',
            style: AppTextStyles.titleMedium.copyWith(color: textPrimary)),
        actions: [
          if (summaryAsync.asData != null && rosterAsync.asData != null)
            summaryAsync.maybeWhen(
              data: (summary) => IconButton(
                tooltip: 'Copy WhatsApp Reminder',
                icon: Icon(Icons.share_outlined, color: textPrimary),
                onPressed: () => _copyWhatsAppReminder(summary),
              ),
              orElse: () => const SizedBox.shrink(),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Class Selector (for Council & Admins) ───
            if (isCouncilOrAdmin) ...[
              allClassesAsync.maybeWhen(
                data: (classes) {
                  if (classes.isEmpty) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: borderColor),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: classes.any((c) => c.classId == selectedClassId)
                            ? selectedClassId
                            : classes.first.classId,
                        isExpanded: true,
                        dropdownColor: colorScheme.surface,
                        style: TextStyle(color: textPrimary, fontSize: 13),
                        icon: Icon(Icons.arrow_drop_down, color: textSecondary),
                        items: classes.map((c) {
                          return DropdownMenuItem(
                            value: c.classId,
                            child: Text(
                                '${c.className}  •  ${c.totalRegistered} registered'),
                          );
                        }).toList(),
                        onChanged: (newClassId) {
                          if (newClassId != null) {
                            ref.read(selectedClassIdProvider.notifier).state =
                                newClassId;
                          }
                        },
                      ),
                    ),
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),
            ],

            // ─── Honest Registration Stats Card ───
            summaryAsync.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(
                  message: AppErrorHandler.message(
                      e, 'Registration statistics are unavailable.'),
                  onRetry: () => ref.invalidate(
                      classAdoptionSummaryProvider(selectedClassId))),
              data: (summary) {
                return Column(
                  children: [
                    _RegistrationStatsCard(summary: summary),
                    AppSpacing.gapH12,
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: borderColor),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                        ),
                        icon: Icon(Icons.copy_rounded,
                            size: 16, color: textPrimary),
                        label: Text(
                          'Copy WhatsApp Class Nudge',
                          style: TextStyle(color: textPrimary, fontSize: 13),
                        ),
                        onPressed: () => _copyWhatsAppReminder(summary),
                      ),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            // ─── Search & Filters ───
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Student Roster',
                    style: AppTextStyles.titleMedium
                        .copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Search Bar
            TextField(
              style: TextStyle(fontSize: 13, color: textPrimary),
              decoration: InputDecoration(
                hintText: 'Search by student name or roll number...',
                hintStyle: TextStyle(fontSize: 13, color: textSecondary),
                prefixIcon: Icon(Icons.search, size: 18, color: textSecondary),
                filled: true,
                fillColor: colorScheme.surface,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  borderSide: BorderSide(color: borderColor),
                ),
              ),
              onChanged: (val) =>
                  setState(() => _searchQuery = val.trim().toLowerCase()),
            ),
            const SizedBox(height: 12),

            // Segmented Filter Tabs
            Row(
              children: [
                _buildFilterChip(context, 'All', 0),
                const SizedBox(width: 8),
                _buildFilterChip(context, 'Joined', 1),
                const SizedBox(width: 8),
                _buildFilterChip(context, 'Pending', 2),
              ],
            ),
            const SizedBox(height: 14),

            // ─── Student Roster List ───
            rosterAsync.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(
                  message: AppErrorHandler.message(
                      e, 'We couldn’t load this class roster.'),
                  onRetry: () =>
                      ref.invalidate(classRosterProvider(selectedClassId))),
              data: (students) {
                final filtered = students.where((s) {
                  // Search filter
                  final matchQuery = _searchQuery.isEmpty ||
                      s.fullName.toLowerCase().contains(_searchQuery) ||
                      s.rollNo.toLowerCase().contains(_searchQuery);
                  if (!matchQuery) return false;

                  // Status filter
                  if (_filterIndex == 1) return s.isOnboarded;
                  if (_filterIndex == 2) return !s.isOnboarded;
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyView(
                    icon: Icons.people_outline,
                    title: 'No Students Found',
                    subtitle:
                        'No students in this class section match your filters.',
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final student = filtered[i];
                    return _StudentRosterTile(student: student);
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(BuildContext context, String label, int index) {
    final selected = _filterIndex == index;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    return GestureDetector(
      onTap: () => setState(() => _filterIndex = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? colorScheme.primary : colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? colorScheme.primary
                : AppColors.adaptiveBorder(brightness),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.bold : FontWeight.w500,
            color: selected
                ? colorScheme.onPrimary
                : AppColors.adaptiveTextSecondary(brightness),
          ),
        ),
      ),
    );
  }
}

class _StudentRosterTile extends StatelessWidget {
  const _StudentRosterTile({required this.student});
  final StudentRosterItem student;

  @override
  Widget build(BuildContext context) {
    final initial =
        student.fullName.isNotEmpty ? student.fullName[0].toUpperCase() : 'S';
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final statusColor = student.isOnboarded
        ? AppColors.adaptiveSuccess(brightness)
        : AppColors.adaptiveWarning(brightness);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor:
                student.isOnboarded ? colorScheme.primary : borderColor,
            child: Text(
              initial,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color:
                    student.isOnboarded ? colorScheme.onPrimary : textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.fullName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${student.rollNo} • ${student.email}',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: statusColor.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  student.isOnboarded
                      ? Icons.check_circle
                      : Icons.hourglass_empty,
                  size: 12,
                  color: statusColor,
                ),
                const SizedBox(width: 4),
                Text(
                  student.isOnboarded ? 'Joined' : 'Pending',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Registration Stats Card ───────────────────────────────────────────────────

class _RegistrationStatsCard extends StatelessWidget {
  const _RegistrationStatsCard({required this.summary});
  final ClassAdoptionSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final brightness = theme.brightness;
    final border = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final muted = AppColors.adaptiveTextSecondary(brightness);

    String latestText = 'No registrations yet';
    if (summary.latestJoin != null) {
      final diff = DateTime.now().difference(summary.latestJoin!);
      if (diff.inDays == 0) {
        latestText = 'Today';
      } else if (diff.inDays == 1) {
        latestText = 'Yesterday';
      } else if (diff.inDays < 7) {
        latestText = '${diff.inDays} days ago';
      } else if (diff.inDays < 30) {
        latestText = '${(diff.inDays / 7).floor()} week(s) ago';
      } else {
        latestText = '${(diff.inDays / 30).floor()} month(s) ago';
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary.className,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          // Three stat tiles
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  value: '${summary.totalRegistered}',
                  label: 'Registered',
                  icon: Icons.people_alt_outlined,
                  color: cs.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  value: '${summary.joinedThisWeek}',
                  label: 'This week',
                  icon: Icons.trending_up_rounded,
                  color: AppColors.adaptiveSuccess(brightness),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  value: '${summary.joinedThisMonth}',
                  label: 'This month',
                  icon: Icons.calendar_month_outlined,
                  color: AppColors.adaptiveWarning(brightness),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Last join row
          Row(
            children: [
              Icon(Icons.access_time_rounded, size: 13, color: muted),
              const SizedBox(width: 6),
              Text(
                'Latest registration: $latestText',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  final String value;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: AppColors.adaptiveTextSecondary(brightness),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
