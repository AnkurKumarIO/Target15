import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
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
    final profile = ref.watch(currentProfileProvider).value;
    final cohort = ref.watch(crCohortProvider).value;
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    final activeBranch = ref.watch(activeShellBranchProvider);
    final isAcademicsVisible = activeBranch == null || activeBranch == 1;
    final hasUnreadClass = ref.watch(hasUnreadAcademicsClassProvider);
    final hasUnreadDept = ref.watch(hasUnreadAcademicsDeptProvider);
    final hasUnreadTnp = ref.watch(hasUnreadAcademicsTnpProvider);
    final drDeptId = rolesState?.deptCouncilRoles
        .where((r) => r.isLead)
        .firstOrNull
        ?.departmentId;
    final effectiveClassId =
        profile?.classId ?? ((rolesState?.isCr ?? false) ? cohort?.classId : null);
    final effectiveDeptId = profile?.departmentId ??
        ((rolesState?.isCr ?? false) ? cohort?.departmentId : null) ??
        drDeptId;
    final effectiveDeptCode =
        profile?.department?.code ?? cohort?.departmentCode;
    final effectiveStudentYear =
        profile?.year ?? profile?.classModel?.year ?? cohort?.year;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textSecondary = AppColors.adaptiveTextSecondary(theme.brightness);

    return Column(
      children: [
        Container(
          color: colorScheme.surface,
          child: TabBar(
            controller: _tabs,
            labelColor: colorScheme.primary,
            unselectedLabelColor: textSecondary,
            indicatorColor: colorScheme.primary,
            indicatorSize: TabBarIndicatorSize.tab,
            tabs: [
              Tab(
                child: TabLabelWithDot(
                  label: 'Class',
                  showDot: hasUnreadClass,
                ),
              ),
              Tab(
                child: TabLabelWithDot(
                  label: 'Department',
                  showDot: hasUnreadDept,
                ),
              ),
              Tab(
                child: TabLabelWithDot(
                  label: 'TNP',
                  showDot: hasUnreadTnp,
                ),
              ),
            ],
          ),
        ),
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
    final canPost = ref.watch(canPostClassProvider);
    final rolesState = ref.watch(effectiveUserRolesProvider).value;
    // Class Adoption & Login Tracker inside Academics is for that class's CR/ACR
    // (or Admin); DR views student statistics strictly inside the DR Dashboard.
    final isCr = rolesState?.isCr ?? false;
    final canTrack =
        (rolesState?.isAdmin ?? false) || (rolesState?.isCrOf(classId) ?? false);

    if (classId == null) {
      return Column(
        children: [
          if (isCr) const _CrDeptStudentsBanner(),
          Expanded(
            child: Center(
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
            ),
          ),
        ],
      );
    }

    final Widget? header = (isCr || canTrack)
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isCr) const _CrDeptStudentsBanner(),
              if (canTrack) _ClassAdoptionBanner(classId: classId!),
            ],
          )
        : null;

    return GroupFeed(
      postsAsync: postsAsync,
      canPost: canPost,
      groupType: GroupType.classGroup,
      scopeId: classId,
      emptyTitle: 'No Announcements',
      emptySubtitle: 'Your CR / ACR hasn\'t posted anything yet.',
      emptyIcon: Icons.announcement_outlined,
      headerWidget: header,
    );
  }
}

class _ClassAdoptionBanner extends StatelessWidget {
  const _ClassAdoptionBanner({required this.classId});
  final String classId;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    return GestureDetector(
      onTap: () => context.push('/adoption'),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF5B8FD4).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border:
              Border.all(color: const Color(0xFF5B8FD4).withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.how_to_reg_outlined,
                color: Color(0xFF5B8FD4), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Class Adoption & Login Tracker',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Track enrolled students & copy WhatsApp reminders',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, size: 12, color: textSecondary),
          ],
        ),
      ),
    );
  }
}

class _CrDeptStudentsBanner extends ConsumerWidget {
  const _CrDeptStudentsBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cohort = ref.watch(crCohortProvider).value;
    final studentsAsync = ref.watch(crYearStudentsProvider);
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    final countText = studentsAsync.when(
      data: (list) => cohort?.hasDeptAndYear == true ? '${list.length}' : '—',
      loading: () => '...',
      error: (_, __) => '—',
    );
    final scopeText = cohort?.hasDeptAndYear == true
        ? '${cohort!.displayLabel} • Total students'
        : 'Department & same-year roster';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xxs,
      ),
      child: Material(
        color: infoColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: () => context.push(AppRoutes.crStudents),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: infoColor.withValues(alpha: 0.30)),
            ),
            child: Row(
              children: [
                Icon(Icons.groups_rounded, color: infoColor, size: 22),
                AppSpacing.gapW12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cohort?.hasDeptAndYear == true
                            ? '$countText Students in ${cohort!.displayLabel}'
                            : 'Department Students Directory',
                        style: AppTextStyles.titleSmall.copyWith(
                          color: textPrimary,
                        ),
                      ),
                      AppSpacing.gapH4,
                      Text(
                        '$scopeText • Tap for roll-sorted names & emails',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: infoColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Text(
                    countText,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: infoColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                AppSpacing.gapW8,
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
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
    final canPost = ref.watch(canPostDeptProvider);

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
      canPost: canPost,
      groupType: GroupType.department,
      scopeId: departmentId,
      emptyTitle: 'No Department News',
      emptySubtitle: 'Council events and department notices will appear here.',
      emptyIcon: Icons.business_outlined,
      headerWidget: _SectionBanner(
        icon: Icons.business_outlined,
        title: 'Department Council',
        subtitle: 'Tap to view council members & your year CRs',
        color: const Color(0xFF00B894),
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
    final canPost = ref.watch(canPostTnpProvider(departmentId));

    return GroupFeed(
      postsAsync: postsAsync,
      canPost: canPost,
      groupType: GroupType.tnp,
      scopeId: departmentId,
      emptyTitle: 'No TNP Notices',
      emptySubtitle:
          'Campus recruitment and placement notices will appear here.',
      emptyIcon: Icons.work_outline,
      headerWidget: const _SectionBanner(
        icon: Icons.work_outline,
        title: 'Training & Placement',
        subtitle: 'Campus drives · PPTs · Placement notices',
        color: Color(0xFFE17055),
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
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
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
                    style: TextStyle(
                        color: AppColors.adaptiveTextSecondary(
                            Theme.of(context).brightness),
                        fontSize: 12)),
              ],
            ),
          ),
          if (onTap != null)
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: onTap == null
          ? content
          : Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: content,
              ),
            ),
    );
  }
}
