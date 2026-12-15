import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

/// Internal enum for the dept-council named constructors. Kept at library
/// level (not inside RoleGate) so named constructors can reference it without
/// exposing a private type in public API.
enum _DeptGateMode { canPost, lead, anyMember }

/// Conditionally shows [child] based on the current user's role.
///
/// NOTE: UI hiding is convenience only. Real enforcement lives in
/// Supabase RLS policies and DB helper functions.
///
/// ## Usage
///
/// ```dart
/// // SC-only widget
/// RoleGate(
///   allowedRoles: [AppRole.councilMember],
///   child: ApprovalsBanner(),
/// )
///
/// // CR of a specific class
/// RoleGate(
///   allowedRoles: [AppRole.classRep],
///   scopeId: classId,
///   child: PostButton(),
/// )
///
/// // Any dept council member who can post to that department's feed
/// RoleGate.deptPost(
///   departmentId: deptId,
///   child: PostButton(),
/// )
///
/// // DR/ADR only
/// RoleGate.deptLead(
///   departmentId: deptId,
///   child: ManageMembersButton(),
/// )
/// ```
class RoleGate extends ConsumerWidget {
  /// Standard gate: show [child] if user has at least one of [allowedRoles].
  /// Pass [scopeId] to scope [AppRole.classRep] or [AppRole.clubMember].
  const RoleGate({
    super.key,
    required this.allowedRoles,
    required this.child,
    this.fallback = const SizedBox.shrink(),
    this.scopeId,
  })  : _deptMode = null,
        _departmentId = null;

  /// Gate: show [child] if user can post to [departmentId]'s group feed.
  /// (Any dept council member with can_post = true, or admin.)
  const RoleGate.deptPost({
    super.key,
    required String departmentId,
    required this.child,
    this.fallback = const SizedBox.shrink(),
  })  : allowedRoles = const [],
        scopeId = null,
        _deptMode = _DeptGateMode.canPost,
        _departmentId = departmentId;

  /// Gate: show [child] if user is DR or ADR of [departmentId].
  const RoleGate.deptLead({
    super.key,
    required String departmentId,
    required this.child,
    this.fallback = const SizedBox.shrink(),
  })  : allowedRoles = const [],
        scopeId = null,
        _deptMode = _DeptGateMode.lead,
        _departmentId = departmentId;

  /// Gate: show [child] if user is any member of [departmentId]'s council.
  const RoleGate.deptCouncil({
    super.key,
    required String departmentId,
    required this.child,
    this.fallback = const SizedBox.shrink(),
  })  : allowedRoles = const [],
        scopeId = null,
        _deptMode = _DeptGateMode.anyMember,
        _departmentId = departmentId;

  final List<AppRole> allowedRoles;
  final Widget child;
  final Widget fallback;

  /// Scope for [AppRole.classRep] (classId) or [AppRole.clubMember] (clubId).
  final String? scopeId;

  final _DeptGateMode? _deptMode;
  final String? _departmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rolesAsync = ref.watch(effectiveUserRolesProvider);

    return rolesAsync.maybeWhen(
      data: (rolesState) {
        if (rolesState.isAdmin) return child;

        // ── Dept-council named constructors ───────────────────────────────────
        if (_deptMode != null && _departmentId != null) {
          final allowed = switch (_deptMode) {
            _DeptGateMode.canPost => rolesState.canPostToDept(_departmentId),
            _DeptGateMode.lead => rolesState.isDeptCouncilLeadOf(_departmentId),
            _DeptGateMode.anyMember =>
              rolesState.isDeptCouncilMemberOf(_departmentId),
          };
          return allowed ? child : fallback;
        }

        // ── Standard AppRole check ────────────────────────────────────────────
        final hasMatch = allowedRoles.any((role) {
          switch (role) {
            case AppRole.classRep:
              // Covers year-1 (user_roles) and year 2–5 (dept_council_members)
              return scopeId != null
                  ? rolesState.isCrOf(scopeId)
                  : rolesState.isCr;
            case AppRole.clubMember:
              return scopeId != null
                  ? rolesState.isClubMemberOf(scopeId)
                  : rolesState.hasRole(AppRole.clubMember);
            case AppRole.classDr:
              // Deprecated path — maps to dept council lead
              return rolesState.isDeptCouncilLead;
            case AppRole.sportsSecretary:
              // Deprecated path — maps to new sports sec check
              return rolesState.isSportsSec;
            default:
              return rolesState.hasRole(role);
          }
        });

        return hasMatch ? child : fallback;
      },
      orElse: () => fallback,
    );
  }
}
