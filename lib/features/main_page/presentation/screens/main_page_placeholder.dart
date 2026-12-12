import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/campus_post_card.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/feed_filter_bar.dart';
import 'package:college_buddy/features/main_page/presentation/screens/create_post_sheet.dart';

class MainPagePlaceholder extends ConsumerWidget {
  const MainPagePlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    final canCreatePost = ref.watch(canCreateCampusPostProvider);
    final feedAsync = ref.watch(campusFeedProvider);

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final background = AppColors.adaptiveBackground(brightness);
    final surface = AppColors.adaptiveSurface(brightness);
    final border = AppColors.adaptiveBorder(brightness);
    final muted = AppColors.adaptiveTextSecondary(brightness);
    final text = AppColors.adaptiveTextPrimary(brightness);

    final userName = profile?.fullName ?? 'VNIT Student';
    final userSubtitle = profile?.department != null
        ? '${profile!.department!.code} • Year ${profile.year ?? 1}'
        : (profile?.rollNo ?? 'Campus Member');

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: RefreshIndicator(
          color: colorScheme.primary,
          backgroundColor: surface,
          onRefresh: () async {
            ref.invalidate(campusFeedProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── Header & Greeting ───
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              userSubtitle,
                              style: AppTextStyles.labelSmall
                                  .copyWith(color: muted),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Hello, $userName',
                              style: AppTextStyles.displayMedium.copyWith(
                                color: text,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // New Post Shortcut (roles only — hidden for normal students)
                      if (canCreatePost)
                        IconButton(
                          tooltip: 'Post Notice or Event',
                          style: IconButton.styleFrom(
                            backgroundColor: surface,
                            side: BorderSide(color: border),
                          ),
                          icon: Icon(Icons.add, color: text),
                          onPressed: () {
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => const CreatePostSheet(),
                            );
                          },
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 4),

                // ─── Section Header ───
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Campus Announcements',
                          style: AppTextStyles.titleMedium.copyWith(
                            color: text,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      // My Submissions button (roles only)
                      if (canCreatePost)
                        TextButton.icon(
                          icon:
                              const Icon(Icons.inventory_2_outlined, size: 14),
                          label: const Text('My Posts',
                              style: TextStyle(fontSize: 12)),
                          style: TextButton.styleFrom(
                            foregroundColor: muted,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                          ),
                          onPressed: () => context.push('/my-posts'),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // ─── Filter Bar (Kind, Club, Date) ───
                const FeedFilterBar(),
                const SizedBox(height: 12),

                // ─── Feed List ───
                feedAsync.when(
                  loading: () => const LoadingView(),
                  error: (e, _) => ErrorView(message: e.toString()),
                  data: (posts) {
                    if (posts.isEmpty) {
                      return const EmptyView(
                        icon: Icons.event_note_outlined,
                        title: 'No Announcements Found',
                        subtitle:
                            'No approved posts match your selected filters.',
                      );
                    }

                    return ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      itemCount: posts.length,
                      itemBuilder: (context, i) =>
                          CampusPostCard(post: posts[i]),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
