import 'package:college_buddy/features/posts/feed_search.dart';
import '../../../auth/data/dev_auth_provider.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import '../../domain/campus_post_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/feed_pages.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/feed_filter_bar.dart';

class MainPagePlaceholder extends ConsumerWidget {
  const MainPagePlaceholder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final feedAsync = ref.watch(campusFeedProvider);
    final search = ref.watch(campusSearchProvider);

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final background = AppColors.adaptiveBackground(brightness);
    final surface = AppColors.adaptiveSurface(brightness);

    final now = DateTime.now();
    final name = profile?.fullName?.trim().split(RegExp(r'\s+')).first;
    final year = profile?.year ?? profile?.classModel?.year;
    final details = [
      if (profile?.department != null) profile!.department!.code,
      if (year != null) 'Year $year',
      if (profile?.classModel != null) 'Section ${profile!.classModel!.section}'
    ];
    final events = ((ref.watch(devModeProvider)
                ? null
                : ref.watch(upcomingCampusEventsProvider).valueOrNull) ??
            feedAsync.valueOrNull ??
            const <CampusPostModel>[])
        .where(
            (p) => p.kind == PostKind.event && p.startsAt?.isAfter(now) == true)
        .toList()
      ..sort((a, b) => a.startsAt!.compareTo(b.startsAt!));
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final date = MaterialLocalizations.of(context).formatFullDate(now);
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: RefreshIndicator(
          color: colorScheme.primary,
          backgroundColor: surface,
          onRefresh: () async {
            ref.invalidate(upcomingCampusEventsProvider);
            ref.invalidate(campusFeedProvider);
            await ref
                .read(campusFeedProvider.future)
                .then<void>((_) {}, onError: (_, __) {});
          },
          child: CustomScrollView(
            key: const PageStorageKey('home-feed'),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    if (search.isEmpty)
                      Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: Semantics(
                              header: true,
                              child: CampusBanner(
                                  facade: true,
                                  child: FractionallySizedBox(
                                      widthFactor: 1,
                                      child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: FractionallySizedBox(
                                              widthFactor: .56,
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                        date
                                                            .replaceFirst(
                                                                ', ${now.year}',
                                                                '')
                                                            .toUpperCase(),
                                                        style: TextStyle(
                                                            color: AppColors
                                                                .bannerGold(Theme.of(
                                                                        context)
                                                                    .brightness),
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                            letterSpacing:
                                                                .65)),
                                                    const SizedBox(height: 12),
                                                    FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: Text(
                                                            '$greeting,',
                                                            style: AppTextStyles
                                                                .titleLarge
                                                                .copyWith(
                                                                    fontSize:
                                                                        23,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w800))),
                                                    Text(
                                                        name?.isNotEmpty == true
                                                            ? name!
                                                            : 'Student',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: AppTextStyles
                                                            .displayMedium
                                                            .copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800)),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                        details.isEmpty
                                                            ? profile?.rollNo ??
                                                                'Campus Member'
                                                            : details
                                                                .join('  ·  '),
                                                        style: TextStyle(
                                                            fontSize: 12,
                                                            color: AppColors
                                                                .bannerSecondary(
                                                                    brightness)))
                                                  ]))))))),
                    if (search.isEmpty && events.isNotEmpty)
                      _UpcomingEvents(events),
                    // ─── Section Header ───
                    Padding(
                      key: const ValueKey('home-search'),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: FeedSearch(
                        title: Semantics(
                            header: true,
                            child: const SectionTitle('Campus Announcements')),
                        hint: 'Search campus posts',
                        initialQuery: search,
                        onChanged: (value) => ref
                            .read(campusSearchProvider.notifier)
                            .state = value,
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ─── Filter Bar (Kind, Club, Date) ───
                    const FeedFilterBar(),
                    const SizedBox(height: 12),
                  ])),
              feedAsync.when(
                loading: () => const SliverToBoxAdapter(child: LoadingView()),
                error: (e, _) => SliverToBoxAdapter(
                    child: ErrorView(
                        message: AppErrorHandler.message(
                            e, 'We couldn’t load campus announcements.'),
                        onRetry: () => ref.invalidate(campusFeedProvider))),
                data: (posts) {
                  if (posts.isEmpty) {
                    if (search.isNotEmpty) {
                      return const SliverToBoxAdapter(
                          child: EmptyView(
                              icon: Icons.search_off,
                              title: 'No matching posts',
                              subtitle:
                                  'Try different words or adjust your filters.'));
                    }
                    return const SliverToBoxAdapter(
                        child: EmptyView(
                      icon: Icons.event_note_outlined,
                      title: 'No Announcements Found',
                      subtitle:
                          'No approved posts match your selected filters.',
                    ));
                  }
                  return FeedPages(posts);
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingEvents extends StatelessWidget {
  const _UpcomingEvents(this.events);
  final List<CampusPostModel> events;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent =
        theme.brightness == Brightness.dark ? AppColors.gold : AppColors.bronze;
    final local = MaterialLocalizations.of(context);
    Widget eventCard(CampusPostModel post, {bool inSheet = false}) {
      final date = post.startsAt!.toLocal();
      final month = local.formatMonthYear(date).split(' ').first;
      return Card(
          margin: const EdgeInsets.only(top: 8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
              onTap: () {
                if (inSheet) Navigator.of(context).pop();
                context.push('/post/${post.id}');
              },
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Container(
                        width: 58,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                            color: theme.brightness == Brightness.dark
                                ? AppColors.gold.withValues(alpha: .16)
                                : AppColors.champagne,
                            borderRadius: BorderRadius.circular(12)),
                        child: Column(children: [
                          Text('${date.day}',
                              style: AppTextStyles.titleLarge.copyWith(
                                  fontSize: 24,
                                  color: accent,
                                  fontWeight: FontWeight.w800)),
                          Text(
                              month.characters.take(3).toString().toUpperCase(),
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: accent))
                        ])),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(post.title,
                              style: AppTextStyles.titleMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          for (final item in [
                            (
                              Icons.schedule_rounded,
                              TimeOfDay.fromDateTime(date).format(context)
                            ),
                            if (post.venue?.isNotEmpty == true)
                              (Icons.place_outlined, post.venue!)
                          ])
                            Row(children: [
                              Icon(item.$1,
                                  size: 14,
                                  color: theme.colorScheme.onSurfaceVariant),
                              const SizedBox(width: 6),
                              Expanded(
                                  child: Text(item.$2,
                                      style: theme.textTheme.bodySmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis))
                            ])
                        ])),
                    const Icon(Icons.chevron_right, size: 20)
                  ]))));
    }

    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(children: [
          Row(children: [
            const Expanded(child: SectionTitle('Upcoming events')),
            if (events.length > 1)
              TextButton(
                  style: TextButton.styleFrom(foregroundColor: accent),
                  onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      useSafeArea: true,
                      builder: (_) => ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                          itemCount: events.length + 1,
                          itemBuilder: (_, i) => i == 0
                              ? const SectionTitle('Upcoming events')
                              : eventCard(events[i - 1], inSheet: true))),
                  child: const Text('View all'))
          ]),
          eventCard(events.first)
        ]));
  }
}
