import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:college_buddy/core/widgets/unread_red_dot.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../../data/communities_providers.dart';
import '../../domain/group_post_model.dart';
import '../widgets/group_feed.dart';

class SportsScreen extends ConsumerStatefulWidget {
  const SportsScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<SportsScreen> createState() => _SportsScreenState();
}

class _SportsScreenState extends ConsumerState<SportsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 2,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
      vsync: this,
    );
    _tabs.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant SportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTabIndex != widget.initialTabIndex) {
      _tabs.index = widget.initialTabIndex.clamp(0, 1);
    }
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final isFirstYear = profile?.year == 1;
    final activeBranch = ref.watch(activeShellBranchProvider);
    final isSportsVisible = activeBranch == null || activeBranch == 3;
    final hasUnreadSports = ref.watch(hasUnreadSportsMainProvider);
    final hasUnreadIntramural = ref.watch(hasUnreadIntramuralProvider);

    if (isFirstYear) {
      return Column(
        children: [
          CampusTabs(controller: _tabs, tabs: [
            TabLabelWithDot(label: 'Sports', showDot: hasUnreadSports),
            TabLabelWithDot(label: 'Intramural', showDot: hasUnreadIntramural)
          ]),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _SportsTab(isActive: isSportsVisible && _tabs.index == 0),
                _IntramuralTab(isActive: isSportsVisible && _tabs.index == 1),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Expanded(child: _SportsTab(isActive: isSportsVisible)),
      ],
    );
  }
}

class _SportsTab extends ConsumerWidget {
  const _SportsTab({required this.isActive});
  final bool isActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;

    // Prefer the profile's own department. Fall back to the department the
    // user is assigned to as Sports Secretary — covers the edge case where
    // profile.departmentId is null or differs from the assigned scope.
    final departmentId = profile?.departmentId ??
        rolesState?.deptCouncilRoles
            .where((r) => r.isSportsSec)
            .firstOrNull
            ?.departmentId;

    final postsAsync = ref.watch(sportsPostsProvider(departmentId));
    ref.watch(hasUnreadSportsMainProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: isActive && postsAsync.hasValue,
      routes: const ['/sports-feed'],
    );
    final canPost = ref.watch(canPostSportsProvider(departmentId));

    return GroupFeed(
      postsAsync: postsAsync,
      canPost: canPost,
      groupType: GroupType.sports,
      scopeId: departmentId,
      emptyTitle: 'No Sports Notices',
      emptySubtitle:
          'Trials, selections and inter-college events will appear here.',
      emptyIcon: Icons.sports_outlined,
      headerWidget: const CampusHeader(
          margin: EdgeInsets.fromLTRB(16, 8, 16, 6),
          icon: Icons.sports_score_outlined,
          title: 'Sports Noticeboard',
          subtitle: 'Selections · Trials · Inter-college · Inter-department'),
    );
  }
}

class _IntramuralTab extends ConsumerWidget {
  const _IntramuralTab({required this.isActive});
  final bool isActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(intramuralPostsProvider);
    ref.watch(hasUnreadIntramuralProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: isActive && postsAsync.hasValue,
      routes: const ['/sports'],
    );
    final canPost = ref.watch(canPostIntramuralProvider);

    return GroupFeed(
      postsAsync: postsAsync,
      canPost: canPost,
      groupType: GroupType.intramural,
      emptyTitle: 'No Intramural Events',
      emptySubtitle: 'First-year intra-batch tournaments will appear here.',
      emptyIcon: Icons.emoji_events_outlined,
      headerWidget: const CampusHeader(
          margin: EdgeInsets.fromLTRB(16, 8, 16, 6),
          icon: Icons.emoji_events_outlined,
          title: '1st Year Intramurals',
          subtitle: 'Intra-batch sports events for first-year students'),
    );
  }
}
