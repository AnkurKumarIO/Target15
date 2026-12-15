import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/campus_post_card.dart';

/// Full-page screen — keeps its own Scaffold + AppBar.
/// Used when navigating directly to /council/approvals.
class CouncilApprovalsScreen extends ConsumerWidget {
  const CouncilApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: const Text('Council Approvals'),
      ),
      body: const CouncilApprovalsBody(),
    );
  }
}

/// Body-only widget — embed this inside a tab that already has a Scaffold.
class CouncilApprovalsBody extends ConsumerStatefulWidget {
  const CouncilApprovalsBody({super.key});

  @override
  ConsumerState<CouncilApprovalsBody> createState() =>
      _CouncilApprovalsBodyState();
}

class _CouncilApprovalsBodyState extends ConsumerState<CouncilApprovalsBody> {
  PostKind? _filterKind;

  Future<void> _approve(
      BuildContext context, WidgetRef ref, String postId) async {
    try {
      final repo = ref.read(campusFeedRepositoryProvider);
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id ?? 'council-head-001';

      await repo.approvePost(postId, userId);
      ref.invalidate(pendingApprovalsProvider);
      ref.invalidate(campusFeedProvider);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Post approved and published to campus feed!'),
              backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(e,
                  'We couldn’t confirm approval. Refresh the review queue.')),
              backgroundColor: AppColors.danger),
        );
      }
    }
  }

  void _showRejectDialog(BuildContext context, WidgetRef ref, String postId) {
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final dialogTheme = Theme.of(dialogCtx);
        final brightness = dialogTheme.brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
          title: Text(
            'Reject Post Submission',
            style: TextStyle(color: AppColors.adaptiveTextPrimary(brightness)),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Provide a clear reason for the author explaining why this post was rejected or what changes are required.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.adaptiveTextSecondary(brightness),
                  ),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: reasonCtrl,
                  label: 'Rejection Reason *',
                  hint:
                      'e.g. Please specify the faculty advisor name or correct venue...',
                  maxLines: 3,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Reason is required';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(
                'Cancel',
                style: TextStyle(
                    color: AppColors.adaptiveTextSecondary(brightness)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final reason = reasonCtrl.text.trim();
                Navigator.pop(dialogCtx);

                try {
                  final repo = ref.read(campusFeedRepositoryProvider);
                  final supabase = ref.read(supabaseClientProvider);
                  final userId =
                      supabase.auth.currentUser?.id ?? 'council-head-001';

                  await repo.rejectPost(postId, reason, userId);
                  ref.invalidate(pendingApprovalsProvider);
                  ref.invalidate(campusFeedProvider);

                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Post rejected with feedback.'),
                          backgroundColor: AppColors.warning),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text(AppErrorHandler.message(e,
                              'We couldn’t confirm the rejection. Refresh the review queue.')),
                          backgroundColor: AppColors.danger),
                    );
                  }
                }
              },
              child: const Text('Reject Post'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingAsync = ref.watch(pendingApprovalsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Filter bar ────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  selected: _filterKind == null,
                  onTap: () => setState(() => _filterKind = null),
                  brightness: brightness,
                  colorScheme: colorScheme,
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Events',
                  selected: _filterKind == PostKind.event,
                  onTap: () => setState(() => _filterKind = PostKind.event),
                  brightness: brightness,
                  colorScheme: colorScheme,
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Notices',
                  selected: _filterKind == PostKind.notice,
                  onTap: () => setState(() => _filterKind = PostKind.notice),
                  brightness: brightness,
                  colorScheme: colorScheme,
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Recruitment',
                  selected: _filterKind == PostKind.recruitment,
                  onTap: () =>
                      setState(() => _filterKind = PostKind.recruitment),
                  brightness: brightness,
                  colorScheme: colorScheme,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // ── List ──────────────────────────────────────────────────────────
        Expanded(
          child: pendingAsync.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(
                message:
                    AppErrorHandler.message(e, 'We couldn’t load submissions.'),
                onRetry: () => ref.invalidate(pendingApprovalsProvider)),
            data: (allPosts) {
              final posts = _filterKind == null
                  ? allPosts
                  : allPosts.where((p) => p.kind == _filterKind).toList();

              if (allPosts.isEmpty) {
                return const EmptyView(
                  icon: Icons.check_circle_outline,
                  title: 'All Clear!',
                  subtitle:
                      'There are no pending posts awaiting Council approval right now.',
                );
              }

              if (posts.isEmpty) {
                return EmptyView(
                  icon: Icons.filter_list,
                  title: 'No ${_filterKind?.displayName ?? ''} Posts',
                  subtitle: 'No pending posts match this filter.',
                );
              }

              return RefreshIndicator(
                color: colorScheme.primary,
                backgroundColor: colorScheme.surface,
                onRefresh: () async => ref.invalidate(pendingApprovalsProvider),
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: posts.length + 1, // +1 for count header
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Text(
                          '${posts.length} post${posts.length == 1 ? '' : 's'} waiting',
                          style: TextStyle(
                            fontSize: 12,
                            color: textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }
                    final post = posts[i - 1];
                    return Column(
                      children: [
                        CampusPostCard(
                            post: post,
                            showStatusBadge: true,
                            allowDelete: true),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.danger,
                                    side: const BorderSide(
                                        color: AppColors.danger),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusMd),
                                    ),
                                  ),
                                  icon: const Icon(Icons.close, size: 16),
                                  label: const Text('Reject'),
                                  onPressed: () =>
                                      _showRejectDialog(context, ref, post.id),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.success,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusMd),
                                    ),
                                  ),
                                  icon: const Icon(Icons.check, size: 16),
                                  label: const Text('Approve'),
                                  onPressed: () =>
                                      _approve(context, ref, post.id),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ── Filter chip ───────────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.brightness,
    required this.colorScheme,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Brightness brightness;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? (brightness == Brightness.dark
                  ? AppColors.gold
                  : colorScheme.primary)
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? (brightness == Brightness.dark
                    ? AppColors.gold
                    : colorScheme.primary)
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
