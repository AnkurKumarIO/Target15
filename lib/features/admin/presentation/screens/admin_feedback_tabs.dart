import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/design_tokens.dart';
import '../../../../core/errors/app_error_handler.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../feedback/data/feedback_repository.dart';
import '../../../roles/presentation/role_provider.dart';

final _canManageFeedback = Provider<bool>(
  (ref) =>
      ref.watch(effectiveUserRolesProvider).asData?.value.isAdmin == true &&
      !ref.watch(studentViewModeProvider),
);

String _formatDate(DateTime dt) {
  final local = dt.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final min = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  return '${local.day} ${months[local.month - 1]} ${local.year} · $hour:$min $period';
}

Future<void> _refreshProvider<T>(
  WidgetRef ref,
  AutoDisposeFutureProvider<T> provider,
) async {
  ref.invalidate(provider);
  await ref.read(provider.future).then<void>((_) {}, onError: (Object _) {});
}

/// Admin tab showing average rating and student app reviews with student identity.
class AdminReviewsTab extends ConsumerWidget {
  const AdminReviewsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(_canManageFeedback)) {
      return const Center(child: Text('Admin access required.'));
    }

    final reviewsAsync = ref.watch(adminReviewsProvider);
    final theme = Theme.of(context);
    final starColor =
        theme.brightness == Brightness.dark ? AppColors.gold : AppColors.bronze;

    return reviewsAsync.when(
      skipLoadingOnRefresh: false,
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
        message: AppErrorHandler.message(e, 'We couldn’t load app reviews.'),
        onRetry: () => ref.invalidate(adminReviewsProvider),
      ),
      data: (reviews) {
        final total = reviews.length;
        final average = total == 0
            ? 0.0
            : reviews.fold<int>(0, (sum, r) => sum + r.rating) / total;

        return RefreshIndicator(
          onRefresh: () => _refreshProvider(ref, adminReviewsProvider),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            children: [
              _AverageRatingBanner(
                average: average,
                totalReviews: total,
                starColor: starColor,
              ),
              AppSpacing.gapH16,
              if (reviews.isEmpty)
                const EmptyView(
                  icon: Icons.star_outline_rounded,
                  title: 'No reviews yet',
                  subtitle:
                      'Student star ratings and optional feedback will appear here.',
                )
              else
                for (final review in reviews)
                  _ReviewCard(review: review, starColor: starColor),
            ],
          ),
        );
      },
    );
  }
}

class _AverageRatingBanner extends StatelessWidget {
  const _AverageRatingBanner({
    required this.average,
    required this.totalReviews,
    required this.starColor,
  });

  final double average;
  final int totalReviews;
  final Color starColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = AppColors.adaptiveTextSecondary(theme.brightness);
    final roundedStars = average.round();

    return Card(
      child: Padding(
        padding: AppSpacing.paddingMd,
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Average Rating',
                  style: AppTextStyles.labelMedium.copyWith(color: secondary),
                ),
                AppSpacing.gapH4,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      totalReviews == 0 ? '—' : average.toStringAsFixed(1),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      ' / 5',
                      style:
                          AppTextStyles.titleSmall.copyWith(color: secondary),
                    ),
                  ],
                ),
              ],
            ),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    5,
                    (i) => Icon(
                      i < roundedStars
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      size: 20,
                      color: i < roundedStars ? starColor : secondary,
                    ),
                  ),
                ),
                AppSpacing.gapH4,
                Text(
                  '$totalReviews review${totalReviews == 1 ? '' : 's'}',
                  style: AppTextStyles.bodySmall.copyWith(color: secondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.starColor,
  });

  final AppReviewRecord review;
  final Color starColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = AppColors.adaptiveTextSecondary(theme.brightness);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: AppSpacing.paddingMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (int i = 1; i <= 5; i++)
                  Icon(
                    i <= review.rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 18,
                    color: i <= review.rating ? starColor : secondary,
                  ),
                AppSpacing.gapW8,
                Text(
                  '${review.rating} / 5',
                  style: AppTextStyles.labelLarge
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                _VersionPlatformLabel(
                  appVersion: review.appVersion,
                  platform: review.platform,
                ),
              ],
            ),
            AppSpacing.gapH12,
            if (review.message.isNotEmpty)
              Text(review.message, style: AppTextStyles.bodyMedium)
            else
              Text(
                'No written message',
                style: AppTextStyles.bodySmall.copyWith(
                  color: secondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            const Divider(height: 20),
            _StudentIdentityFooter(
              fullName: review.fullName,
              rollNo: review.rollNo,
              email: review.email,
              createdAt: review.createdAt,
            ),
          ],
        ),
      ),
    );
  }
}

enum _ReportFilter { all, unresolved, resolved }

/// Admin tab listing student problem reports with resolve/reopen status toggles.
class AdminProblemReportsTab extends ConsumerStatefulWidget {
  const AdminProblemReportsTab({super.key});

  @override
  ConsumerState<AdminProblemReportsTab> createState() =>
      _AdminProblemReportsTabState();
}

class _AdminProblemReportsTabState
    extends ConsumerState<AdminProblemReportsTab> {
  _ReportFilter _filter = _ReportFilter.all;
  final Set<String> _updatingIds = <String>{};

  Future<void> _toggleStatus(ProblemReportRecord report) async {
    if (_updatingIds.contains(report.id)) return;
    final nextResolved = !report.isResolved;
    setState(() => _updatingIds.add(report.id));
    try {
      await ref.read(feedbackRepositoryProvider).setProblemReportResolved(
            reportId: report.id,
            resolved: nextResolved,
          );
      ref.invalidate(adminProblemReportsProvider);
      ref.invalidate(unresolvedReportCountProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextResolved
                ? 'Marked as resolved (auto-deletes after 15 days).'
                : 'Marked as not resolved.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorHandler.message(
              e,
              'Could not update report status. Please try again.',
              submission: true,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingIds.remove(report.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(_canManageFeedback)) {
      return const Center(child: Text('Admin access required.'));
    }

    final reportsAsync = ref.watch(adminProblemReportsProvider);
    final secondary =
        AppColors.adaptiveTextSecondary(Theme.of(context).brightness);

    return reportsAsync.when(
      skipLoadingOnRefresh: false,
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
        message:
            AppErrorHandler.message(e, 'We couldn’t load problem reports.'),
        onRetry: () => ref.invalidate(adminProblemReportsProvider),
      ),
      data: (reports) {
        final unresolvedCount = reports.where((r) => !r.isResolved).length;
        final resolvedCount = reports.length - unresolvedCount;
        final filtered = switch (_filter) {
          _ReportFilter.all => reports,
          _ReportFilter.unresolved =>
            reports.where((r) => !r.isResolved).toList(),
          _ReportFilter.resolved => reports.where((r) => r.isResolved).toList(),
        };

        return RefreshIndicator(
          onRefresh: () => _refreshProvider(ref, adminProblemReportsProvider),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('All (${reports.length})'),
                    selected: _filter == _ReportFilter.all,
                    onSelected: (_) =>
                        setState(() => _filter = _ReportFilter.all),
                  ),
                  ChoiceChip(
                    label: Text('Not Resolved ($unresolvedCount)'),
                    selected: _filter == _ReportFilter.unresolved,
                    onSelected: (_) =>
                        setState(() => _filter = _ReportFilter.unresolved),
                  ),
                  ChoiceChip(
                    label: Text('Resolved ($resolvedCount)'),
                    selected: _filter == _ReportFilter.resolved,
                    onSelected: (_) =>
                        setState(() => _filter = _ReportFilter.resolved),
                  ),
                ],
              ),
              AppSpacing.gapH8,
              Text(
                'Resolved reports are automatically removed from the database 15 days after being resolved.',
                style: AppTextStyles.bodySmall.copyWith(color: secondary),
              ),
              AppSpacing.gapH12,
              if (filtered.isEmpty)
                const EmptyView(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'No problem reports here',
                  subtitle: 'Reports matching this filter will appear here.',
                )
              else
                for (final report in filtered)
                  _ProblemReportCard(
                    report: report,
                    updating: _updatingIds.contains(report.id),
                    onToggleStatus: () => _toggleStatus(report),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _ProblemReportCard extends StatelessWidget {
  const _ProblemReportCard({
    required this.report,
    required this.updating,
    required this.onToggleStatus,
  });

  final ProblemReportRecord report;
  final bool updating;
  final VoidCallback onToggleStatus;

  @override
  Widget build(BuildContext context) {
    final resolved = report.isResolved;
    final statusColor = resolved ? AppColors.success : AppColors.warning;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: AppSpacing.paddingMd,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    resolved ? 'Resolved' : 'Not Resolved',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                _VersionPlatformLabel(
                  appVersion: report.appVersion,
                  platform: report.platform,
                ),
              ],
            ),
            AppSpacing.gapH12,
            Text(report.message, style: AppTextStyles.bodyMedium),
            const Divider(height: 20),
            _StudentIdentityFooter(
              fullName: report.fullName,
              rollNo: report.rollNo,
              email: report.email,
              createdAt: report.createdAt,
            ),
            AppSpacing.gapH12,
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: updating ? null : onToggleStatus,
                icon: updating
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        resolved
                            ? Icons.refresh_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 18,
                      ),
                label: Text(
                  resolved ? 'Mark Not Resolved' : 'Mark Resolved',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentIdentityFooter extends StatelessWidget {
  const _StudentIdentityFooter({
    required this.fullName,
    required this.rollNo,
    required this.email,
    required this.createdAt,
  });

  final String? fullName;
  final String? rollNo;
  final String? email;
  final DateTime createdAt;

  @override
  Widget build(BuildContext context) {
    final secondary =
        AppColors.adaptiveTextSecondary(Theme.of(context).brightness);
    final nameText =
        (fullName?.trim().isNotEmpty ?? false) ? fullName!.trim() : 'Unknown';
    final roll = rollNo?.trim();
    final address = email?.trim();
    final detailStyle = AppTextStyles.bodySmall.copyWith(color: secondary);
    final submitted = _formatDate(createdAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(nameText,
                  style: AppTextStyles.bodySmall
                      .copyWith(fontWeight: FontWeight.w600)),
              if (roll != null && roll.isNotEmpty)
                Text(roll,
                    semanticsLabel: 'Enrolment number $roll',
                    style: detailStyle),
            ]),
        if (address != null && address.isNotEmpty)
          Text(address, style: detailStyle),
        AppSpacing.gapH4,
        Text(submitted,
            semanticsLabel: 'Submitted $submitted',
            style: AppTextStyles.labelSmall.copyWith(color: secondary)),
      ],
    );
  }
}

class _VersionPlatformLabel extends StatelessWidget {
  const _VersionPlatformLabel({
    required this.appVersion,
    required this.platform,
  });

  final String appVersion;
  final String platform;

  @override
  Widget build(BuildContext context) {
    final secondary =
        AppColors.adaptiveTextSecondary(Theme.of(context).brightness);
    final parts = <String>[
      if (appVersion.isNotEmpty) 'v$appVersion',
      if (platform.isNotEmpty) platform,
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text(
      parts.join(' · '),
      style: AppTextStyles.labelSmall.copyWith(color: secondary),
    );
  }
}
