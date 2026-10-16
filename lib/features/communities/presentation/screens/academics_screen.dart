import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import '../../data/communities_providers.dart';
import '../../domain/group_post_model.dart';
import '../widgets/group_feed.dart';

class AcademicsScreen extends ConsumerStatefulWidget {
  const AcademicsScreen({super.key});

  @override
  ConsumerState<AcademicsScreen> createState() => _AcademicsScreenState();
}

class _AcademicsScreenState extends ConsumerState<AcademicsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).value;

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          child: TabBar(
            controller: _tabs,
            labelColor: AppColors.white,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.white,
            indicatorSize: TabBarIndicatorSize.tab,
            tabs: const [
              Tab(text: 'Class'),
              Tab(text: 'Department'),
              Tab(text: 'TNP'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              // Class announcements
              _ClassTab(classId: profile?.classId),
              // Department news
              _DepartmentTab(departmentId: profile?.departmentId),
              // TNP notices
              _TnpTab(),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClassTab extends ConsumerWidget {
  const _ClassTab({required this.classId});
  final String? classId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(classPostsProvider(classId));
    final canPostAsync = ref.watch(canPostClassProvider);

    if (classId == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Complete your profile to see class announcements.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    return GroupFeed(
      postsAsync: postsAsync,
      canPostAsync: canPostAsync,
      groupType: GroupType.classGroup,
      scopeId: classId,
      emptyTitle: 'No Announcements',
      emptySubtitle: 'Your CR / ACR hasn\'t posted anything yet.',
      emptyIcon: Icons.announcement_outlined,
    );
  }
}

class _DepartmentTab extends ConsumerWidget {
  const _DepartmentTab({required this.departmentId});
  final String? departmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(departmentPostsProvider(departmentId));
    final canPostAsync = ref.watch(canPostDeptProvider);

    if (departmentId == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Complete your profile to see department news.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    return GroupFeed(
      postsAsync: postsAsync,
      canPostAsync: canPostAsync,
      groupType: GroupType.department,
      scopeId: departmentId,
      emptyTitle: 'No Department News',
      emptySubtitle: 'Council events and department notices will appear here.',
      emptyIcon: Icons.business_outlined,
      headerWidget: _SectionBanner(
        icon: Icons.business_outlined,
        title: 'Department',
        subtitle: 'Council events · General department information',
        color: const Color(0xFF00B894),
      ),
    );
  }
}

class _TnpTab extends ConsumerWidget {
  const _TnpTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(tnpPostsProvider);
    final canPostAsync = ref.watch(canPostTnpProvider);

    return GroupFeed(
      postsAsync: postsAsync,
      canPostAsync: canPostAsync,
      groupType: GroupType.tnp,
      emptyTitle: 'No TNP Notices',
      emptySubtitle: 'Campus recruitment and placement notices will appear here.',
      emptyIcon: Icons.work_outline,
      headerWidget: _SectionBanner(
        icon: Icons.work_outline,
        title: 'Training & Placement',
        subtitle: 'Campus drives · PPTs · Placement notices',
        color: const Color(0xFFE17055),
      ),
    );
  }
}

class _SectionBanner extends StatelessWidget {
  const _SectionBanner({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withValues(alpha: 0.2), color.withValues(alpha: 0.05)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 14)),
                Text(subtitle,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
