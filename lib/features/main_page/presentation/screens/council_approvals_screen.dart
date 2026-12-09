import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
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
        title: const Text('Council Approvals', style: AppTextStyles.titleMedium),
      ),
      body: const CouncilApprovalsBody(),
    );
  }
}

/// Body-only widget — embed this inside a tab that already has a Scaffold.
class CouncilApprovalsBody extends ConsumerWidget {
  const CouncilApprovalsBody({super.key});

  Future<void> _approve(BuildContext context, WidgetRef ref, String postId) async {
    try {
      final repo = ref.read(campusFeedRepositoryProvider);
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id ?? 'council-head-001';

      await repo.approvePost(postId, userId);
      ref.invalidate(pendingApprovalsProvider);
      ref.invalidate(campusFeedProvider);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post approved and published to campus feed!'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to approve post: $e'), backgroundColor: AppColors.danger),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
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
                  hint: 'e.g. Please specify the faculty advisor name or correct venue...',
                  maxLines: 3,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Reason is required';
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
                style: TextStyle(color: AppColors.adaptiveTextSecondary(brightness)),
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
                  final userId = supabase.auth.currentUser?.id ?? 'council-head-001';

                  await repo.rejectPost(postId, reason, userId);
                  ref.invalidate(pendingApprovalsProvider);
                  ref.invalidate(campusFeedProvider);

                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Post rejected with feedback.'), backgroundColor: AppColors.warning),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to reject post: $e'), backgroundColor: AppColors.danger),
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
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingAsync = ref.watch(pendingApprovalsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return pendingAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (posts) {
        if (posts.isEmpty) {
          return const EmptyView(
            icon: Icons.check_circle_outline,
            title: 'All Clear!',
            subtitle: 'There are no pending posts awaiting Council approval right now.',
          );
        }

        return RefreshIndicator(
          color: colorScheme.primary,
          backgroundColor: colorScheme.surface,
          onRefresh: () async => ref.refresh(pendingApprovalsProvider),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: posts.length,
            itemBuilder: (context, i) {
              final post = posts[i];
              return Column(
                children: [
                  CampusPostCard(
                    post: post,
                    showStatusBadge: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: AppColors.danger),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                              ),
                            ),
                            icon: const Icon(Icons.close, size: 16),
                            label: const Text('Reject with Reason'),
                            onPressed: () => _showRejectDialog(context, ref, post.id),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                              ),
                            ),
                            icon: const Icon(Icons.check, size: 16),
                            label: const Text('Approve & Publish'),
                            onPressed: () => _approve(context, ref, post.id),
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
    );
  }
}
