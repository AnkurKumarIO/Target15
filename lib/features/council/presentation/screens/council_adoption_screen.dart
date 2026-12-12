import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/adoption/domain/class_adoption_model.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';

/// Full-screen institute-wide adoption view for Student Council.
///
/// Shows every class section grouped by department, sortable and searchable.
/// Reached via "Full View" in the Council Overview tab.
class CouncilAdoptionScreen extends ConsumerStatefulWidget {
  const CouncilAdoptionScreen({super.key});

  @override
  ConsumerState<CouncilAdoptionScreen> createState() =>
      _CouncilAdoptionScreenState();
}

class _CouncilAdoptionScreenState
    extends ConsumerState<CouncilAdoptionScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  // Sort: 0 = dept A-Z, 1 = adoption % low→high, 2 = adoption % high→low
  int _sortIndex = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ClassAdoptionSummary> _sorted(List<ClassAdoptionSummary> all) {
    final q = _query.trim().toLowerCase();
    var list = q.isEmpty
        ? List<ClassAdoptionSummary>.from(all)
        : all
            .where((c) =>
                c.departmentCode.toLowerCase().contains(q) ||
                c.className.toLowerCase().contains(q) ||
                c.section.toLowerCase().contains(q))
            .toList();

    switch (_sortIndex) {
      case 1:
        list.sort((a, b) => a.adoptionRate.compareTo(b.adoptionRate));
      case 2:
        list.sort((a, b) => b.adoptionRate.compareTo(a.adoptionRate));
      default:
        list.sort((a, b) {
          final d = a.departmentCode.compareTo(b.departmentCode);
          if (d != 0) return d;
          final y = a.year.compareTo(b.year);
          if (y != 0) return y;
          return a.section.compareTo(b.section);
        });
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final allAsync = ref.watch(allClassesSummaryProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Student Council',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: colorScheme.primary,
                letterSpacing: 0.5,
              ),
            ),
            Text(
              'Institute Adoption',
              style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: Icon(Icons.refresh_rounded, color: textPrimary),
            onPressed: () => ref.invalidate(allClassesSummaryProvider),
          ),
        ],
      ),
      body: allAsync.when(
        loading: () =>
            const LoadingView(message: 'Loading adoption data...'),
        error: (e, _) => ErrorView(
          message: 'Could not load adoption data: $e',
          onRetry: () => ref.invalidate(allClassesSummaryProvider),
        ),
        data: (all) {
          if (all.isEmpty) {
            return const EmptyView(
              icon: Icons.how_to_reg_outlined,
              title: 'No class data yet',
              subtitle:
                  'Adoption data will appear once classes are set up.',
            );
          }

          // Aggregate for the summary banner
          final totalStudents =
              all.fold<int>(0, (s, c) => s + c.totalEnrolled);
          final totalOnboarded =
              all.fold<int>(0, (s, c) => s + c.onboardedCount);
          final instituteRate = totalStudents > 0
              ? (totalOnboarded / totalStudents * 100)
              : 0.0;

          final sorted = _sorted(all);

          return RefreshIndicator(
            color: colorScheme.primary,
            onRefresh: () async =>
                ref.invalidate(allClassesSummaryProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                // ── Institute summary banner ───────────────────────────
                _SummaryBanner(
                  total: totalStudents,
                  onboarded: totalOnboarded,
                  rate: instituteRate,
                  brightness: brightness,
                  colorScheme: colorScheme,
                  borderColor: borderColor,
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
                const SizedBox(height: 12),
                // ── Search ─────────────────────────────────────────────
                AppTextField(
                  controller: _searchCtrl,
                  hint: 'Search by department, class or section...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon:
                              const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 10),
                // ── Sort chips ─────────────────────────────────────────
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _SortChip(
                        label: 'Dept A–Z',
                        selected: _sortIndex == 0,
                        onTap: () => setState(() => _sortIndex = 0),
                      ),
                      const SizedBox(width: 6),
                      _SortChip(
                        label: 'Lowest first',
                        selected: _sortIndex == 1,
                        onTap: () => setState(() => _sortIndex = 1),
                        icon: Icons.arrow_upward_rounded,
                      ),
                      const SizedBox(width: 6),
                      _SortChip(
                        label: 'Highest first',
                        selected: _sortIndex == 2,
                        onTap: () => setState(() => _sortIndex = 2),
                        icon: Icons.arrow_downward_rounded,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // ── Class rows ─────────────────────────────────────────
                if (sorted.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: Center(
                      child: Text(
                        'No classes match "$_query".',
                        style: TextStyle(color: textSecondary),
                      ),
                    ),
                  )
                else
                  ...sorted.map(
                    (c) => _ClassRow(
                      summary: c,
                      brightness: brightness,
                      borderColor: borderColor,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Summary banner ────────────────────────────────────────────────────────────
class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({
    required this.total,
    required this.onboarded,
    required this.rate,
    required this.brightness,
    required this.colorScheme,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
  });

  final int total;
  final int onboarded;
  final double rate;
  final Brightness brightness;
  final ColorScheme colorScheme;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    final successColor = AppColors.adaptiveSuccess(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);
    final barColor = rate >= 75 ? successColor : warningColor;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.adaptiveCard(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.how_to_reg_outlined,
                  color: colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Institute-wide Adoption',
                  style: AppTextStyles.titleSmall
                      .copyWith(color: textPrimary),
                ),
              ),
              Text(
                '${rate.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: rate / 100,
              minHeight: 7,
              backgroundColor: borderColor,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _Pill(label: '$onboarded joined', color: successColor),
              const SizedBox(width: 8),
              _Pill(
                label: '${total - onboarded} pending',
                color: warningColor,
              ),
              const SizedBox(width: 8),
              _Pill(label: '$total total', color: textSecondary),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Per-class row ─────────────────────────────────────────────────────────────
class _ClassRow extends StatelessWidget {
  const _ClassRow({
    required this.summary,
    required this.brightness,
    required this.borderColor,
    required this.textPrimary,
    required this.textSecondary,
  });

  final ClassAdoptionSummary summary;
  final Brightness brightness;
  final Color borderColor;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    final successColor = AppColors.adaptiveSuccess(brightness);
    final warningColor = AppColors.adaptiveWarning(brightness);
    final barColor =
        summary.adoptionRate >= 75 ? successColor : warningColor;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.adaptiveCard(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Dept badge
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.adaptiveSurfaceVariant(brightness),
                  borderRadius:
                      BorderRadius.circular(AppSpacing.radiusXs),
                ),
                child: Text(
                  summary.departmentCode,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  summary.className,
                  style: AppTextStyles.titleSmall
                      .copyWith(color: textPrimary),
                ),
              ),
              Text(
                '${summary.adoptionRate.toStringAsFixed(0)}%',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: summary.adoptionRate / 100,
              minHeight: 5,
              backgroundColor: borderColor,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${summary.onboardedCount} of ${summary.totalEnrolled} joined'
            ' · ${summary.pendingCount} pending',
            style: TextStyle(fontSize: 11, color: textSecondary),
          ),
        ],
      ),
    );
  }
}

// ── Sort chip ─────────────────────────────────────────────────────────────────
class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          border: Border.all(
            color: selected
                ? colorScheme.primary
                : AppColors.adaptiveBorder(
                    Theme.of(context).brightness),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12,
                  color: selected
                      ? colorScheme.primary
                      : AppColors.adaptiveTextSecondary(
                          Theme.of(context).brightness)),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight:
                    selected ? FontWeight.w600 : FontWeight.normal,
                color: selected
                    ? colorScheme.primary
                    : AppColors.adaptiveTextSecondary(
                        Theme.of(context).brightness),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
