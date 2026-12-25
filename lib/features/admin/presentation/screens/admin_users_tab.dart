import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/admin_providers.dart';
import '../../data/admin_repository.dart';
import '../widgets/admin_confirm_dialog.dart';
import '../../../council/presentation/widgets/sc_profile_helpers.dart';
import '../../../profile/domain/department_model.dart';

class AdminUsersTab extends ConsumerStatefulWidget {
  const AdminUsersTab({super.key});

  @override
  ConsumerState<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends ConsumerState<AdminUsersTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  /// null = show elevated users list; non-empty = show search results
  List<AdminUserRecord>? _searchResults;
  bool _searching = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String q) async {
    final trimmed = q.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _searchResults = null;
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    final results =
        await ref.read(adminRepositoryProvider).searchUsers(trimmed);
    if (mounted) {
      setState(() {
        _searchResults = results;
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Column(
      children: [
        // ── Search bar ───────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Search by name, roll number or email…',
              hintStyle: TextStyle(fontSize: 13, color: textSecondary),
              prefixIcon: Icon(Icons.person_search_outlined,
                  size: 22, color: colorScheme.primary),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.clear, size: 16, color: textSecondary),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {
                          _query = '';
                          _searchResults = null;
                        });
                      },
                    )
                  : null,
              filled: true,
              fillColor: colorScheme.surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                borderSide: BorderSide(color: borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                borderSide: BorderSide(color: borderColor),
              ),
            ),
            onChanged: (v) {
              setState(() => _query = v);
              if (v.trim().length >= 2) _runSearch(v);
              if (v.trim().isEmpty) setState(() => _searchResults = null);
            },
          ),
        ),

        // ── Body ─────────────────────────────────────────────────────────
        Expanded(
          child: _searching
              ? const LoadingView()
              : _searchResults != null
                  ? _buildUserList(
                      context,
                      _searchResults!,
                      emptyTitle: 'No results for "$_query"',
                      emptySubtitle:
                          'Try a different name, roll number or email.',
                    )
                  : RefreshIndicator(
                      color: colorScheme.primary,
                      onRefresh: () async {
                        ref.invalidate(adminElevatedUsersProvider);
                        ref.invalidate(adminDepartmentsProvider);
                        ref.invalidate(adminBranchYearUsersProvider);
                        setState(() => _searchResults = null);
                      },
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                        children: [
                          _ElevatedRolesDropdown(
                            onSelectUser: (u) => _showUserDetail(context, u),
                          ),
                          const SizedBox(height: 12),
                          _BranchwiseDropdown(
                            onSelectUser: (u) => _showUserDetail(context, u),
                          ),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildUserList(
    BuildContext context,
    List<AdminUserRecord> users, {
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    if (users.isEmpty) {
      return EmptyView(
          icon: Icons.people_outline,
          title: emptyTitle,
          subtitle: emptySubtitle);
    }
    return RefreshIndicator(
      color: Theme.of(context).colorScheme.primary,
      onRefresh: () async {
        ref.invalidate(adminElevatedUsersProvider);
        ref.invalidate(adminDepartmentsProvider);
        ref.invalidate(adminBranchYearUsersProvider);
        setState(() => _searchResults = null);
      },
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        itemCount: users.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) => _UserCard(
          user: users[i],
          onRoleTap: () => _showUserDetail(context, users[i]),
        ),
      ),
    );
  }

  // ── User detail bottom sheet ──────────────────────────────────────────────

  void _showUserDetail(BuildContext context, AdminUserRecord user) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        maxChildSize: 0.85,
        builder: (_, controller) => _UserDetailSheet(
          user: user,
          scrollController: controller,
          onRolesChanged: () {
            ref.invalidate(adminElevatedUsersProvider);
            ref.invalidate(adminUsersProvider);
            ref.invalidate(adminStatsProvider);
            ref.invalidate(adminBranchYearUsersProvider);
            if (_query.trim().isNotEmpty) _runSearch(_query);
          },
        ),
      ),
    );
  }
}

// ── Top-level Users Dropdowns ─────────────────────────────────────────────────

class _DropdownSectionCard extends StatelessWidget {
  const _DropdownSectionCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    this.countLabel,
    required this.children,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final String? countLabel;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Material(
      color: AppColors.adaptiveCard(brightness),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            0,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
          leading: Container(
            padding: AppSpacing.paddingXs,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Icon(icon, size: 20, color: accentColor),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.titleSmall.copyWith(
                    color: textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (countLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                  child: Text(
                    countLabel!,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(fontSize: 11, color: textSecondary),
          ),
          children: children,
        ),
      ),
    );
  }
}

class _ElevatedRolesDropdown extends ConsumerWidget {
  const _ElevatedRolesDropdown({required this.onSelectUser});
  final ValueChanged<AdminUserRecord> onSelectUser;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final elevatedAsync = ref.watch(adminElevatedUsersProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textSecondary = AppColors.adaptiveTextSecondary(theme.brightness);

    return _DropdownSectionCard(
      icon: Icons.verified_user_outlined,
      accentColor: colorScheme.primary,
      title: 'Elevated Roles',
      subtitle: 'Admins, Student Council, Mentors, Clubs & Reps',
      countLabel: elevatedAsync.maybeWhen(
        data: (users) => '${users.length}',
        orElse: () => null,
      ),
      children: [
        elevatedAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(12),
            child: InlineFailure(
              message: AppErrorHandler.message(
                  e, 'We couldn’t load elevated users.'),
              onRetry: () => ref.invalidate(adminElevatedUsersProvider),
            ),
          ),
          data: (users) {
            if (users.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No one has been assigned a council, admin or club role yet.',
                  style: TextStyle(fontSize: 12, color: textSecondary),
                  textAlign: TextAlign.center,
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < users.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _UserCard(
                    user: users[i],
                    onRoleTap: () => onSelectUser(users[i]),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BranchwiseDropdown extends ConsumerWidget {
  const _BranchwiseDropdown({required this.onSelectUser});
  final ValueChanged<AdminUserRecord> onSelectUser;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deptsAsync = ref.watch(adminDepartmentsProvider);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return _DropdownSectionCard(
      icon: Icons.account_tree_outlined,
      accentColor: infoColor,
      title: 'Branchwise',
      subtitle: 'Select a branch and year to browse all students',
      countLabel: deptsAsync.maybeWhen(
        data: (depts) => '${depts.length} branches',
        orElse: () => null,
      ),
      children: [
        deptsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(12),
            child: InlineFailure(
              message:
                  AppErrorHandler.message(e, 'We couldn’t load departments.'),
              onRetry: () => ref.invalidate(adminDepartmentsProvider),
            ),
          ),
          data: (depts) {
            if (depts.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No departments configured yet.',
                  style: TextStyle(fontSize: 12, color: textSecondary),
                  textAlign: TextAlign.center,
                ),
              );
            }
            final sorted = List<DepartmentModel>.from(depts)
              ..sort((a, b) => a.code.compareTo(b.code));
            return Column(
              children: [
                for (int i = 0; i < sorted.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _BranchDropdownTile(
                    dept: sorted[i],
                    onSelectUser: onSelectUser,
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BranchDropdownTile extends ConsumerStatefulWidget {
  const _BranchDropdownTile({
    required this.dept,
    required this.onSelectUser,
  });

  final DepartmentModel dept;
  final ValueChanged<AdminUserRecord> onSelectUser;

  @override
  ConsumerState<_BranchDropdownTile> createState() =>
      _BranchDropdownTileState();
}

class _BranchDropdownTileState extends ConsumerState<_BranchDropdownTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);

    final yearsSet = <int>{
      1,
      2,
      3,
      4,
      if (widget.dept.code.toUpperCase() == 'ARCH') 5,
    };
    if (_expanded) {
      final classes =
          ref.watch(adminClassesProvider(widget.dept.id)).valueOrNull;
      if (classes != null) {
        for (final c in classes) {
          yearsSet.add(c.year);
        }
      }
    }
    final years = yearsSet.toList()..sort();

    return Material(
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          onExpansionChanged: (v) => setState(() => _expanded = v),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          leading: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              widget.dept.code,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
          ),
          title: Text(
            widget.dept.name,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textPrimary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          children: [
            for (int i = 0; i < years.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _YearDropdownTile(
                dept: widget.dept,
                year: years[i],
                onSelectUser: widget.onSelectUser,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _YearDropdownTile extends ConsumerStatefulWidget {
  const _YearDropdownTile({
    required this.dept,
    required this.year,
    required this.onSelectUser,
  });

  final DepartmentModel dept;
  final int year;
  final ValueChanged<AdminUserRecord> onSelectUser;

  @override
  ConsumerState<_YearDropdownTile> createState() => _YearDropdownTileState();
}

class _YearDropdownTileState extends ConsumerState<_YearDropdownTile> {
  bool _expanded = false;

  String _yearLabel(int year) {
    return switch (year) {
      1 => '1st Year',
      2 => '2nd Year',
      3 => '3rd Year',
      4 => '4th Year',
      5 => '5th Year',
      _ => 'Year $year',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    final query = BranchYearQuery(
      departmentId: widget.dept.id,
      year: widget.year,
    );
    final usersAsync =
        _expanded ? ref.watch(adminBranchYearUsersProvider(query)) : null;

    return Material(
      color: AppColors.adaptiveCard(brightness),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          onExpansionChanged: (v) => setState(() => _expanded = v),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          leading: Icon(Icons.school_outlined, size: 17, color: textSecondary),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  _yearLabel(widget.year),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              if (usersAsync != null)
                usersAsync.maybeWhen(
                  data: (users) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusFull),
                    ),
                    child: Text(
                      '${users.length}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  loading: () => const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 1.8),
                  ),
                  orElse: () => const SizedBox.shrink(),
                ),
            ],
          ),
          children: [
            if (usersAsync != null)
              usersAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(8),
                  child: InlineFailure(
                    message: AppErrorHandler.message(
                        e, 'We couldn’t load students for this year.'),
                    onRetry: () =>
                        ref.invalidate(adminBranchYearUsersProvider(query)),
                  ),
                ),
                data: (users) {
                  if (users.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No students found in ${widget.dept.code} • ${_yearLabel(widget.year)}.',
                        style: TextStyle(fontSize: 11.5, color: textSecondary),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (int i = 0; i < users.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _UserCard(
                          user: users[i],
                          onRoleTap: () => widget.onSelectUser(users[i]),
                        ),
                      ],
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

// ── User card ─────────────────────────────────────────────────────────────────

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user, required this.onRoleTap});
  final AdminUserRecord user;
  final VoidCallback onRoleTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final initial = (user.fullName?.isNotEmpty ?? false)
        ? user.fullName![0].toUpperCase()
        : user.email[0].toUpperCase();

    return GestureDetector(
      onTap: onRoleTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: user.isAdmin
                  ? AppColors.danger.withValues(alpha: 0.15)
                  : colorScheme.primary.withValues(alpha: 0.1),
              child: Text(
                initial,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: user.isAdmin ? AppColors.danger : colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName ?? user.email,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (user.rollNo != null) user.rollNo!,
                      if (user.departmentCode != null) user.departmentCode!,
                      if (user.year != null) 'Year ${user.year}',
                    ].join(' · '),
                    style: TextStyle(fontSize: 11, color: textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (user.hasElevatedRole) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: user.roles
                          .where((r) => r != 'student')
                          .map((r) => _RoleBadge(role: r))
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: textSecondary),
          ],
        ),
      ),
    );
  }
}

// ── Role badge ────────────────────────────────────────────────────────────────

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.role});
  final String role;

  Color _color(BuildContext context) {
    switch (role) {
      case 'admin':
        return AppColors.danger;
      case 'council_member':
        return Theme.of(context).colorScheme.primary;
      case 'student_mentor':
        return AppColors.adaptiveInfo(Theme.of(context).brightness);
      case 'club_member':
        return AppColors.accentInk(Theme.of(context).brightness);
      default:
        return AppColors.warning;
    }
  }

  String _label() {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'council_member':
        return 'SC';
      case 'student_mentor':
        return 'Mentor';
      case 'club_member':
        return 'Club';
      case 'class_rep':
        return 'CR';
      default:
        return role;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _color(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: c.withValues(alpha: 0.3)),
      ),
      child: Text(
        _label(),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: c),
      ),
    );
  }
}

// ── User detail sheet ─────────────────────────────────────────────────────────

class _UserDetailSheet extends ConsumerWidget {
  const _UserDetailSheet({
    required this.user,
    required this.scrollController,
    required this.onRolesChanged,
  });

  final AdminUserRecord user;
  final ScrollController scrollController;
  final VoidCallback onRolesChanged;

  static const _grantableRoles = [
    'council_member',
    'student_mentor',
    'admin',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Column(
      children: [
        // Handle
        const SizedBox(height: 10),
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: borderColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: colorScheme.primary.withValues(alpha: 0.1),
                child: Text(
                  (user.fullName?.isNotEmpty ?? false)
                      ? user.fullName![0].toUpperCase()
                      : user.email[0].toUpperCase(),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName ?? 'No name',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      user.email,
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Divider(height: 24, color: borderColor),

        Expanded(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              // ── Profile info ───────────────────────────────────────────
              _InfoRow('Roll No', user.rollNo ?? '—'),
              _InfoRow('Department', user.departmentCode ?? '—'),
              _InfoRow('Year', user.year != null ? 'Year ${user.year}' : '—'),
              _InfoRow('Onboarded', user.isOnboarded ? 'Yes' : 'No'),
              const SizedBox(height: 20),

              // ── Current roles ──────────────────────────────────────────
              Text(
                'Current Roles',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ...user.roles.map((role) => _RoleManageRow(
                    role: role,
                    userId: user.id,
                    userName: user.fullName ?? user.email,
                    canRemove: role != 'student' &&
                        !(role == 'admin' &&
                            user.id == ref.watch(currentUserProvider)?.id),
                    onRemoved: onRolesChanged,
                  )),
              const SizedBox(height: 20),

              // ── Grant role ─────────────────────────────────────────────
              Text(
                'Grant Role',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _grantableRoles
                    .where((r) => !user.roles.contains(r))
                    .map((r) => _GrantRoleChip(
                          role: r,
                          userId: user.id,
                          userName: user.fullName ?? user.email,
                          rollNo: user.rollNo,
                          onGranted: onRolesChanged,
                        ))
                    .toList(),
              ),
              if (_grantableRoles.every((r) => user.roles.contains(r)))
                Text(
                  'All grantable roles already assigned.',
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(label,
                style: TextStyle(fontSize: 12, color: textSecondary)),
          ),
          Text(value,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textPrimary)),
        ],
      ),
    );
  }
}

class _RoleManageRow extends ConsumerWidget {
  const _RoleManageRow({
    required this.role,
    required this.userId,
    required this.userName,
    required this.canRemove,
    required this.onRemoved,
  });

  final String role;
  final String userId;
  final String userName;
  final bool canRemove;
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          _RoleBadge(role: role),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _roleLabel(role),
              style: TextStyle(
                fontSize: 12,
                color: AppColors.adaptiveTextPrimary(brightness),
              ),
            ),
          ),
          if (canRemove)
            IconButton(
              icon: const Icon(Icons.remove_circle_outline,
                  size: 18, color: AppColors.danger),
              tooltip: 'Remove role',
              visualDensity: VisualDensity.compact,
              onPressed: () async {
                final confirmed = await confirmAdminAction(
                  context,
                  title: 'Remove Role?',
                  message:
                      'Are you sure you want to remove ${_roleLabel(role)} from $userName?',
                  confirmLabel: 'Remove Role',
                  isDestructive: true,
                );
                if (!confirmed || !context.mounted) return;
                try {
                  await ref
                      .read(adminRepositoryProvider)
                      .removeUserRole(userId, role);
                  onRemoved();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'Removed ${_roleLabel(role)} from $userName.'),
                        backgroundColor: AppColors.warning,
                      ),
                    );
                    Navigator.pop(context);
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppErrorHandler.message(
                            e,
                            'Could not remove role. Please try again.',
                          ),
                        ),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                  }
                }
              },
            ),
        ],
      ),
    );
  }

  String _roleLabel(String r) {
    switch (r) {
      case 'admin':
        return 'System Administrator';
      case 'council_member':
        return 'Student Council Member';
      case 'student_mentor':
        return 'Student Mentor';
      case 'club_member':
        return 'Club Member';
      case 'class_rep':
        return 'Class Representative';
      case 'student':
        return 'Student (base role)';
      default:
        return r;
    }
  }
}

class _GrantRoleChip extends ConsumerWidget {
  const _GrantRoleChip({
    required this.role,
    required this.userId,
    required this.userName,
    required this.rollNo,
    required this.onGranted,
  });

  final String role;
  final String userId;
  final String userName;
  final String? rollNo;
  final VoidCallback onGranted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    return ActionChip(
      label: Text(
        '+ ${_label()}',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      backgroundColor: colorScheme.primary.withValues(alpha: 0.08),
      side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.3)),
      labelStyle: TextStyle(color: colorScheme.primary),
      onPressed: () async {
        String? scPost;
        if (role == 'council_member') {
          scPost = await showScPostPickerDialog(
            context: context,
            title: 'Select Student Council Post',
            subtitle:
                'Appointing a Student Council member requires assigning their Post.',
            confirmLabel: 'Appoint',
          );
          if (scPost == null || !context.mounted) return;
        }
        final rollInfo = (rollNo?.trim().isNotEmpty ?? false)
            ? ' (${rollNo!.trim()})'
            : '';
        final postInfo = scPost != null ? ' ($scPost)' : '';
        final confirmed = await confirmAdminAction(
          context,
          title: 'Confirm Role Assignment',
          message:
              'Grant ${_label()}$postInfo role to $userName$rollInfo?'
              '${role == 'admin' ? '\n\nWarning: Admin access grants full control over the entire platform.' : ''}',
          confirmLabel: 'Confirm Grant',
        );
        if (!confirmed || !context.mounted) return;
        try {
          await ref
              .read(adminRepositoryProvider)
              .grantUserRole(userId, role, portfolio: scPost);
          onGranted();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  scPost != null
                      ? 'Student Council ($scPost) granted.'
                      : '${_label()} role granted.',
                ),
                backgroundColor: AppColors.success,
              ),
            );
            Navigator.pop(context);
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppErrorHandler.message(
                    e,
                    'Could not grant role. Please try again.',
                  ),
                ),
                backgroundColor: AppColors.danger,
              ),
            );
          }
        }
      },
    );
  }

  String _label() {
    switch (role) {
      case 'council_member':
        return 'Student Council';
      case 'student_mentor':
        return 'Student Mentor';
      case 'admin':
        return 'Admin';
      default:
        return role;
    }
  }
}
