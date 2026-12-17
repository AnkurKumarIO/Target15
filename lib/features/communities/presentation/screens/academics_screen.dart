import '../../../../core/supabase/supabase_client.dart';
import '../../data/academic_cache.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import '../widgets/class_schedule.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/unread_red_dot.dart';
import 'package:college_buddy/features/cr/data/cr_providers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../../data/communities_providers.dart';
import '../../domain/group_post_model.dart';
import '../widgets/group_feed.dart';
import 'dept_council_directory_screen.dart';

class AcademicsScreen extends ConsumerStatefulWidget {
  const AcademicsScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  final int initialTabIndex;

  @override
  ConsumerState<AcademicsScreen> createState() => _AcademicsScreenState();
}

class _AcademicsScreenState extends ConsumerState<AcademicsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 3,
      initialIndex: widget.initialTabIndex,
      vsync: this,
    );
    _tabs.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant AcademicsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTabIndex != widget.initialTabIndex) {
      _tabs.index = widget.initialTabIndex;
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
    final cohort = ref.watch(crCohortProvider).valueOrNull;
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    final activeBranch = ref.watch(activeShellBranchProvider);
    final isAcademicsVisible = activeBranch == null || activeBranch == 1;
    final hasUnreadClass = ref.watch(hasUnreadAcademicsClassProvider);
    final hasUnreadDept = ref.watch(hasUnreadAcademicsDeptProvider);
    final hasUnreadTnp = ref.watch(hasUnreadAcademicsTnpProvider);
    final drDeptId = rolesState?.deptCouncilRoles
        .where((r) => r.isLead)
        .firstOrNull
        ?.departmentId;
    final effectiveClassId = profile?.classId ??
        ((rolesState?.isCr ?? false) ? cohort?.classId : null);
    final effectiveDeptId = profile?.departmentId ??
        ((rolesState?.isCr ?? false) ? cohort?.departmentId : null) ??
        drDeptId;
    final effectiveDeptCode =
        profile?.department?.code ?? cohort?.departmentCode;
    final effectiveStudentYear =
        profile?.year ?? profile?.classModel?.year ?? cohort?.year;
    return Column(
      children: [
        Row(children: [
          Expanded(
              child: CampusTabs(controller: _tabs, tabs: [
            TabLabelWithDot(label: 'Class', showDot: hasUnreadClass),
            TabLabelWithDot(label: 'Department', showDot: hasUnreadDept),
            TabLabelWithDot(label: 'TNP', showDot: hasUnreadTnp),
          ])),
          if (AcademicCache.supported)
            IconButton(
                tooltip: 'Read recent notices offline',
                icon: const Icon(Icons.offline_pin_outlined),
                onPressed: () async {
                  final uid = ref.read(currentUserProvider)?.id;
                  final scope =
                      _tabs.index == 0 ? effectiveClassId : effectiveDeptId;
                  final channel = AcademicCache.channels[_tabs.index];
                  if (uid == null || scope == null) return;
                  try {
                    final items = await AcademicCache.read(uid, channel, scope);
                    if (!context.mounted ||
                        ref.read(currentUserProvider)?.id != uid) {
                      return;
                    }
                    await showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        builder: (_) => Consumer(builder: (context, ref, _) {
                              if (ref.watch(currentUserProvider)?.id != uid) {
                                return const SizedBox.shrink();
                              }
                              return FractionallySizedBox(
                                  heightFactor: .78,
                                  child: ListView(
                                      padding: const EdgeInsets.all(16),
                                      children: [
                                        Text('Recent notices · Offline',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge),
                                        const Text(
                                            'Text only. Saved for up to 24 hours. Reconnect to check for changes.'),
                                        if (items.isEmpty)
                                          const ListTile(
                                              title: Text(
                                                  'No recent notices saved for this tab.')),
                                        for (final item in items)
                                          Card(
                                              child: ListTile(
                                                  title: Text((item['title']
                                                          as String?) ??
                                                      'Notice'),
                                                  subtitle: SelectableText(
                                                      item['body'] as String)))
                                      ]));
                            }));
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Saved notices are unavailable.')));
                    }
                  }
                })
        ]),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              // Class announcements
              _ClassTab(
                classId: effectiveClassId,
                isActive: isAcademicsVisible && _tabs.index == 0,
              ),
              // Department news
              _DepartmentTab(
                departmentId: effectiveDeptId,
                departmentCode: effectiveDeptCode,
                studentYear: effectiveStudentYear,
                isActive: isAcademicsVisible && _tabs.index == 1,
              ),
              // TNP notices
              _TnpTab(
                departmentId: effectiveDeptId,
                isActive: isAcademicsVisible && _tabs.index == 2,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClassTab extends ConsumerWidget {
  const _ClassTab({required this.classId, required this.isActive});
  final String? classId;
  final bool isActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(classPostsProvider(classId));
    ref.watch(hasUnreadAcademicsClassProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: isActive && postsAsync.hasValue,
      routes: const ['/academics'],
    );
    if (classId == null) {
      return Center(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: Text(
            'Complete your profile to see class announcements.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.adaptiveTextSecondary(
                Theme.of(context).brightness,
              ),
            ),
          ),
        ),
      );
    }

    final profile = ref.watch(currentProfileProvider).valueOrNull;
    return GroupFeed(
      headerWidget: ClassSchedule(
          posts: postsAsync.valueOrNull ?? const [],
          cohort: [
            if (profile?.department != null) profile!.department!.code,
            if (profile?.year != null) 'Year ${profile!.year}',
            if (profile?.classModel != null) profile!.classModel!.section
          ].join(' · ')),
      postsAsync: postsAsync,
      canPost: false,
      readOnly: true,
      allowDelete: false,
      groupType: GroupType.classGroup,
      scopeId: classId,
      emptyTitle: 'No Announcements',
      emptySubtitle: 'Your CR / ACR hasn\'t posted anything yet.',
      emptyIcon: Icons.announcement_outlined,
    );
  }
}

class _DepartmentTab extends ConsumerWidget {
  const _DepartmentTab({
    required this.departmentId,
    required this.isActive,
    this.departmentCode,
    this.studentYear,
  });

  final String? departmentId;
  final bool isActive;
  final String? departmentCode;
  final int? studentYear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(departmentPostsProvider(departmentId));
    ref.watch(hasUnreadAcademicsDeptProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: isActive && postsAsync.hasValue,
      routes: const ['/dept-notices'],
    );

    if (departmentId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Complete your profile to see department news.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color:
                  AppColors.adaptiveTextSecondary(Theme.of(context).brightness),
            ),
          ),
        ),
      );
    }

    return GroupFeed(
      postsAsync: postsAsync,
      canPost: false,
      readOnly: true,
      allowDelete: false,
      groupType: GroupType.department,
      scopeId: departmentId,
      emptyTitle: 'No Department News',
      emptySubtitle: 'Council events and department notices will appear here.',
      emptyIcon: Icons.business_outlined,
      headerWidget: CampusHeader(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        icon: Icons.business_outlined,
        title: 'Department Council',
        subtitle: 'Council members and your year’s CRs',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DeptCouncilDirectoryScreen(
              departmentId: departmentId!,
              departmentCode: departmentCode,
              studentYear: studentYear,
            ),
          ),
        ),
      ),
    );
  }
}

class _TnpTab extends ConsumerWidget {
  const _TnpTab({required this.departmentId, required this.isActive});

  final String? departmentId;
  final bool isActive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final postsAsync = ref.watch(tnpPostsProvider(departmentId));
    ref.watch(hasUnreadAcademicsTnpProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: isActive && postsAsync.hasValue,
      routes: const ['/tnp'],
    );

    return GroupFeed(
      postsAsync: postsAsync,
      canPost: false,
      readOnly: true,
      allowDelete: false,
      groupType: GroupType.tnp,
      scopeId: departmentId,
      emptyTitle: 'No TNP Notices',
      emptySubtitle:
          'Campus recruitment and placement notices will appear here.',
      emptyIcon: Icons.work_outline,
      headerWidget: const CampusHeader(
        margin: EdgeInsets.fromLTRB(16, 8, 16, 6),
        icon: Icons.work_outline,
        title: 'Training & Placement',
        subtitle: 'Campus drives · PPTs · Placement notices',
      ),
    );
  }
}
