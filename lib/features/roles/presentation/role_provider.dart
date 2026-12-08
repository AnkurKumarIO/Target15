import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../auth/data/dev_auth_provider.dart';
import '../domain/app_role.dart';
import '../domain/user_role_model.dart';
import '../domain/dept_council_member_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// UserRolesState
// ─────────────────────────────────────────────────────────────────────────────

/// Holds the complete role picture for the current user:
///   - [roles]            — institute-level rows from `user_roles`
///   - [deptCouncilRoles] — department-council rows from `department_council_members`
///
/// Permission helpers are split by governance layer:
///   • Campus feed (posts table)  → governed by Student Council
///   • Group channels (group_posts) → self-governed by each role holder
class UserRolesState {
  const UserRolesState({
    required this.roles,
    this.deptCouncilRoles = const [],
  });

  /// Empty state used before the stream emits.
  const UserRolesState.empty()
      : roles = const [],
        deptCouncilRoles = const [];

  /// Institute-level roles (user_roles table).
  final List<UserRoleModel> roles;

  /// Department-council-level roles (department_council_members table).
  final List<DeptCouncilMemberModel> deptCouncilRoles;

  // ── Institute-level helpers ─────────────────────────────────────────────────

  /// Admin bypasses every permission check.
  bool get isAdmin => roles.any((r) => r.role == AppRole.admin);

  /// Student Council member (institute-wide).
  bool get isCouncilMember =>
      isAdmin || roles.any((r) => r.role == AppRole.councilMember);

  /// True if the user has the given [AppRole].
  /// Admins always return true.
  bool hasRole(AppRole role) {
    if (isAdmin) return true;
    return roles.any((r) => r.role == role);
  }

  // ── Department-council helpers ──────────────────────────────────────────────

  /// Is the user a DR of a specific department?
  bool isDrOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isDr,
    );
  }

  /// Is the user a DR or ADR (lead) of a specific department?
  bool isDeptCouncilLeadOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isLead,
    );
  }

  /// Is the user DR or ADR of ANY department?
  bool get isDeptCouncilLead =>
      isAdmin ||
      deptCouncilRoles.any((r) => r.isLead);

  /// Is the user any member of a specific department's council (any post)?
  bool isDeptCouncilMemberOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any((r) => r.departmentId == deptId);
  }

  /// Can the user post to a specific department's group feed?
  /// True for admin, or any dept council member with can_post = true.
  /// SC is intentionally excluded — group feeds are self-governed.
  bool canPostToDept(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.canPost,
    );
  }

  /// Can the user add/remove dept council members for a specific department?
  /// True for admin, or DR/ADR with can_manage_members = true.
  bool canManageDeptCouncilOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isLead && r.canManageMembers,
    );
  }

  // ── CR helpers ──────────────────────────────────────────────────────────────

  /// Is the user a CR of a specific class?
  /// Checks both sources:
  ///   - [deptCouncilRoles] with post='cr' (year 2–5)
  ///   - [roles] with AppRole.classRep and scope_id match (year 1 CRs)
  bool isCrOf(String? classId) {
    if (isAdmin) return true;
    if (classId == null) return false;
    // Year 2–5 CRs
    if (deptCouncilRoles.any((r) => r.isCr && r.classId == classId)) {
      return true;
    }
    // Year-1 CRs (still in user_roles)
    return roles.any(
      (r) => r.role == AppRole.classRep && r.scopeId == classId,
    );
  }

  /// Is the user a CR of any class?
  bool get isCr =>
      isAdmin ||
      deptCouncilRoles.any((r) => r.isCr) ||
      roles.any((r) => r.role == AppRole.classRep);

  // ── TNP Rep helpers ─────────────────────────────────────────────────────────

  /// Is the user a TNP Rep of a specific department?
  bool isTnpRepOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isTnpRep && r.canPost,
    );
  }

  /// Is the user a TNP Rep of ANY department?
  bool get isTnpRep =>
      isAdmin || deptCouncilRoles.any((r) => r.isTnpRep && r.canPost);

  // ── Sports Secretary helpers ────────────────────────────────────────────────

  /// Is the user Sports Secretary of a specific department?
  bool isSportsSecOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isSportsSec && r.canPost,
    );
  }

  /// Is the user Sports Secretary of ANY department?
  bool get isSportsSec =>
      isAdmin || deptCouncilRoles.any((r) => r.isSportsSec && r.canPost);

  // ── Club helpers ────────────────────────────────────────────────────────────

  /// Is the user a member (any role) of a specific club?
  /// Uses the club_member app_role + scope_id from user_roles.
  bool isClubMemberOf(String? clubId) {
    if (isAdmin) return true;
    if (clubId == null) return false;
    return roles.any(
      (r) =>
          r.role == AppRole.clubMember &&
          (r.scopeId == clubId || r.scopeId == null),
    );
  }

  // ── Campus feed helpers (posts table — governed by SC) ──────────────────────

  /// Can the user's campus post skip the SC approval queue?
  /// True for: admin and Student Council only.
  /// DR/ADR are trusted within their own dept channels — NOT on the campus feed.
  bool get isTrustedCampusPoster => isAdmin || isCouncilMember;

  // ── Adoption tracking helpers ───────────────────────────────────────────────

  /// Can the user see adoption metrics for a specific class?
  bool canTrackClassAdoption(String? classId) {
    if (isAdmin || isCouncilMember) return true;
    if (classId == null) return false;
    // CR of that class (new + legacy paths)
    if (isCrOf(classId)) return true;
    // Legacy: old class_dr row scoped to this class
    if (roles.any((r) =>
        r.role == AppRole.classDr &&
        (r.scopeId == classId || r.scopeId == null))) {
      return true;
    }
    // New: dept lead of the department that owns this class
    // (can't resolve dept from classId without a DB call, so approximate)
    return isDeptCouncilLead;
  }

  /// Does the user have any adoption tracking permission at all?
  bool get canTrackAdoption =>
      isAdmin ||
      isCouncilMember ||
      isDeptCouncilLead ||
      isCr ||
      // Legacy: old class_dr rows still in user_roles
      roles.any((r) => r.role == AppRole.classDr || r.role == AppRole.classRep);

  // ── Backwards-compat shims (deprecated callers) ─────────────────────────────

  /// @deprecated Use [isCrOf] instead.
  bool isClassRepOf(String? classId) => isCrOf(classId);

  /// @deprecated Use [isDeptCouncilLeadOf] instead.
  /// Kept for backwards compatibility — checks both old user_roles rows
  /// (classDr with scope_id) and new dept_council_members rows (post='dr'/'adr').
  bool isClassDrOf(String? classId) {
    if (isAdmin) return true;
    if (classId == null) return false;
    // Legacy path: old class_dr rows in user_roles scoped to a class UUID
    if (roles.any((r) =>
        r.role == AppRole.classDr &&
        (r.scopeId == classId || r.scopeId == null))) {
      return true;
    }
    // New path: DR/ADR in dept_council_members (dept-scoped, not class-scoped)
    return isDeptCouncilLead;
  }

  /// @deprecated Use [isSportsSec] instead.
  /// Kept for backwards compatibility — checks both old user_roles rows
  /// (sportsSecretary enum value) and new dept_council_members rows.
  bool get isSportsSecretary =>
      isAdmin ||
      roles.any((r) => r.role == AppRole.sportsSecretary) ||
      deptCouncilRoles.any((r) => r.isSportsSec && r.canPost);

  // ── Display ─────────────────────────────────────────────────────────────────

  /// All unique display names for this user's roles.
  List<String> get roleNames {
    final names = <String>{};
    for (final r in roles) {
      names.add(r.role.displayName);
    }
    for (final d in deptCouncilRoles) {
      names.add(d.displayPost);
    }
    return names.toList();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Providers
// ─────────────────────────────────────────────────────────────────────────────

/// Streams the current user's complete role state in realtime.
/// Combines two Supabase streams: user_roles + department_council_members.
final currentUserRolesProvider = StreamProvider<UserRolesState>((ref) {
  // ── Dev mode: return a fixed student state ──────────────────────────────────
  if (ref.watch(devModeProvider)) {
    return Stream.value(
      const UserRolesState(
        roles: [
          UserRoleModel(
            id: 'dev-role-1',
            userId: 'dev-user-001',
            role: AppRole.student,
          ),
        ],
        deptCouncilRoles: [],
      ),
    );
  }

  final supabase = ref.watch(supabaseClientProvider);
  final user = ref.watch(currentUserProvider);

  if (user == null) {
    return Stream.value(const UserRolesState.empty());
  }

  // ── user_roles stream ───────────────────────────────────────────────────────
  final rolesStream = supabase
      .from('user_roles')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) => data.map(UserRoleModel.fromJson).toList());

  // ── department_council_members stream ───────────────────────────────────────
  final deptStream = supabase
      .from('department_council_members')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) => data.map(DeptCouncilMemberModel.fromJson).toList());

  // ── Combine both streams ────────────────────────────────────────────────────
  // We zip manually: keep the latest value from each stream and re-emit
  // whenever either one updates. Using a simple approach with a local state
  // holder since dart:async's StreamZip only emits when both have values.
  return _combineLatest2(rolesStream, deptStream, (roles, deptRoles) {
    return UserRolesState(roles: roles, deptCouncilRoles: deptRoles);
  });
});

/// Combines two streams, emitting a new value whenever either source updates.
/// Uses the most-recently-emitted value from each stream.
Stream<R> _combineLatest2<A, B, R>(
  Stream<A> streamA,
  Stream<B> streamB,
  R Function(A, B) combiner,
) async* {
  A? latestA;
  B? latestB;

  await for (final _ in Stream<void>.multi((controller) {
    streamA.listen(
      (a) {
        latestA = a;
        controller.add(null);
      },
      onError: controller.addError,
    );
    streamB.listen(
      (b) {
        latestB = b;
        controller.add(null);
      },
      onError: controller.addError,
    );
  })) {
    if (latestA != null && latestB != null) {
      yield combiner(latestA as A, latestB as B);
    }
  }
}
