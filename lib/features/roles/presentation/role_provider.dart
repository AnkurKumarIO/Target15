import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../auth/data/dev_auth_provider.dart';
import '../domain/app_role.dart';
import '../domain/user_role_model.dart';
import '../domain/dept_council_member_model.dart';
import '../domain/club_member_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Dev Role Switcher
// ─────────────────────────────────────────────────────────────────────────────

/// All roles a teammate can preview in dev mode.
/// Each maps to a fully-populated fake [UserRolesState] so every
/// permission check in the app behaves as if the user genuinely holds that role.
enum DevPreviewRole {
  student,
  cr,
  dr,
  adr,
  tnpRep,
  sportsSecretary,
  techSecretary,
  clubHead,
  clubCoreMember,
  studentMentor,
  councilMember,
  admin;

  String get label {
    switch (this) {
      case DevPreviewRole.student:         return 'Student';
      case DevPreviewRole.cr:              return 'CR  (Class Rep)';
      case DevPreviewRole.dr:              return 'DR  (Dept Rep)';
      case DevPreviewRole.adr:             return 'ADR (Asst Dept Rep)';
      case DevPreviewRole.tnpRep:          return 'TNP Rep';
      case DevPreviewRole.sportsSecretary: return 'Sports Sec';
      case DevPreviewRole.techSecretary:   return 'Tech Sec (Dept Council)';
      case DevPreviewRole.clubHead:        return 'Club Head';
      case DevPreviewRole.clubCoreMember:  return 'Core Member';
      case DevPreviewRole.studentMentor:   return 'Student Mentor';
      case DevPreviewRole.councilMember:   return 'Student Council';
      case DevPreviewRole.admin:           return 'Admin';
    }
  }
}

class DevRoleNotifier extends StateNotifier<DevPreviewRole> {
  DevRoleNotifier() : super(DevPreviewRole.student);
  void setRole(DevPreviewRole role) => state = role;
}

final devRoleProvider =
    StateNotifierProvider<DevRoleNotifier, DevPreviewRole>(
  (ref) => DevRoleNotifier(),
);

/// Holds the dev-mode SC profile picture URL when uploaded during a preview session.
final devScPhotoUrlProvider = StateProvider<String?>((ref) => null);

/// Holds an immediate local SC profile photo URL after upload so the UI
/// clears the prompt banner right away even before Realtime emits.
final scPhotoUrlOverrideProvider = StateProvider<String?>((ref) {
  ref.watch(currentUserProvider);
  return null;
});

/// Builds a fake [UserRolesState] matching the chosen [DevPreviewRole].
/// Uses the same fake IDs that dev fixtures already reference throughout the app.
UserRolesState devRolesStateFor(DevPreviewRole role, {String? scPhotoUrl}) {
  const deptId  = 'dept-cse';
  const classId = 'cls-cse-3a';
  const clubId  = 'club-acm';
  const userId  = 'dev-user-001';

  switch (role) {
    case DevPreviewRole.student:
      return const UserRolesState(
        roles: [UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student)],
      );

    case DevPreviewRole.cr:
      return UserRolesState(
        roles: const [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
        ],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'dev-dc-1',
            departmentId: deptId,
            userId: userId,
            post: 'cr',
            classId: classId,
            canPost: true,
            canManageMembers: false,
            createdAt: DateTime(2025),
          ),
        ],
      );

    case DevPreviewRole.dr:
      return UserRolesState(
        roles: const [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
        ],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'dev-dc-2',
            departmentId: deptId,
            userId: userId,
            post: 'dr',
            canPost: true,
            canPostDeptNotices: true,
            canManageMembers: true,
            createdAt: DateTime(2025),
          ),
        ],
      );

    case DevPreviewRole.adr:
      return UserRolesState(
        roles: const [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
        ],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'dev-dc-2b',
            departmentId: deptId,
            userId: userId,
            post: 'adr',
            canPost: true,
            canPostDeptNotices: true,
            canManageMembers: true,
            createdAt: DateTime(2025),
          ),
        ],
      );

    case DevPreviewRole.sportsSecretary:
      return UserRolesState(
        roles: const [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
        ],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'dev-dc-3',
            departmentId: deptId,
            userId: userId,
            post: 'sports_secretary',
            canPost: true,
            canManageMembers: false,
            createdAt: DateTime(2025),
          ),
        ],
      );

    case DevPreviewRole.tnpRep:
      return UserRolesState(
        roles: const [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
        ],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'dev-dc-4',
            departmentId: deptId,
            userId: userId,
            post: 'tnp_rep',
            canPost: true,
            canManageMembers: false,
            createdAt: DateTime(2025),
          ),
        ],
      );

    case DevPreviewRole.techSecretary:
      return UserRolesState(
        roles: const [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
        ],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'dev-dc-5',
            departmentId: deptId,
            userId: userId,
            post: 'technical_secretary',
            canPost: true,
            canPostDeptNotices: true,
            canManageMembers: false,
            createdAt: DateTime(2025),
          ),
        ],
      );

    case DevPreviewRole.clubHead:
      return const UserRolesState(
        roles: [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
          UserRoleModel(
            id: 'dev-r-2',
            userId: userId,
            role: AppRole.clubMember,
            scopeId: clubId,
          ),
        ],
        clubRoles: [
          ClubMemberModel(
            id: 'dev-cm-1',
            clubId: clubId,
            userId: userId,
            role: 'head',
            canPost: true,
            canManageMembers: true,
            createdAt: null,
          ),
        ],
      );

    case DevPreviewRole.councilMember:
      return UserRolesState(
        roles: [
          const UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
          UserRoleModel(
            id: 'dev-r-3',
            userId: userId,
            role: AppRole.councilMember,
            portfolio: 'General Secretary (Male)',
            photoUrl: scPhotoUrl,
          ),
        ],
      );

    case DevPreviewRole.clubCoreMember:
      // Core member with can_manage_members = true (delegated by head)
      // and can_post = true. Cannot promote/demote/remove — head-only actions.
      return const UserRolesState(
        roles: [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
          UserRoleModel(
            id: 'dev-r-2',
            userId: userId,
            role: AppRole.clubMember,
            scopeId: clubId,
          ),
        ],
        clubRoles: [
          ClubMemberModel(
            id: 'dev-cm-2',
            clubId: clubId,
            userId: userId,
            role: 'core_member',
            canPost: true,
            canManageMembers: true,
          ),
        ],
      );

    case DevPreviewRole.studentMentor:
      return const UserRolesState(
        roles: [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
          UserRoleModel(
            id: 'dev-r-5',
            userId: userId,
            role: AppRole.studentMentor,
          ),
        ],
      );

    case DevPreviewRole.admin:
      return const UserRolesState(
        roles: [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
          UserRoleModel(id: 'dev-r-4', userId: userId, role: AppRole.admin),
        ],
      );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// UserRolesState
// ─────────────────────────────────────────────────────────────────────────────

/// Holds the complete role picture for the current user:
///   - [roles]            — institute-level rows from `user_roles`
///   - [deptCouncilRoles] — department-council rows from `department_council_members`
///   - [clubRoles]        — club-membership rows from `club_members`
///
/// Permission helpers are split by governance layer:
///   • Campus feed (posts table)  → governed by Student Council
///   • Group channels (group_posts) → self-governed by each role holder
class UserRolesState {
  const UserRolesState({
    required this.roles,
    this.deptCouncilRoles = const [],
    this.clubRoles = const [],
  });

  /// Empty state used before the stream emits.
  const UserRolesState.empty()
      : roles = const [],
        deptCouncilRoles = const [],
        clubRoles = const [];

  /// Institute-level roles (user_roles table).
  final List<UserRoleModel> roles;

  /// Department-council-level roles (department_council_members table).
  final List<DeptCouncilMemberModel> deptCouncilRoles;

  /// Club-level memberships (club_members table).
  final List<ClubMemberModel> clubRoles;

  // ── Institute-level helpers ─────────────────────────────────────────────────

  bool get isAdmin => roles.any((r) => r.role == AppRole.admin);

  /// Student Council member.
  /// Admin is NOT automatically a council member — admin has their own
  /// dashboard and should not access council approvals or SC-specific UI.
  bool get isCouncilMember =>
      roles.any((r) => r.role == AppRole.councilMember);

  /// Student Mentor appointed by the department.
  bool get isStudentMentor =>
      roles.any((r) => r.role == AppRole.studentMentor);

  UserRoleModel? get councilRole {
    for (final r in roles) {
      if (r.role == AppRole.councilMember) return r;
    }
    return null;
  }

  /// Appointed Student Council post (e.g. "General Secretary (Male)").
  String? get scPost => councilRole?.portfolio;

  /// Uploaded Student Council profile picture URL.
  String? get scPhotoUrl => councilRole?.photoUrl;

  /// True when an appointed SC member still needs to upload their SC photo.
  bool get needsScPhotoUpload =>
      isCouncilMember &&
      (scPhotoUrl == null || scPhotoUrl!.trim().isEmpty);

  bool hasRole(AppRole role) {
    return roles.any((r) => r.role == role);
  }

  // ── Department-council helpers ──────────────────────────────────────────────
  // Admin cannot act as a DR/ADR — they manage departments via /admin,
  // not by masquerading as a dept council lead.

  bool isDrOf(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any((r) => r.departmentId == deptId && r.isDr);
  }

  bool isDeptCouncilLeadOf(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any((r) => r.departmentId == deptId && r.isLead);
  }

  bool get isDeptCouncilLead =>
      deptCouncilRoles.any((r) => r.isLead);

  bool isDeptCouncilMemberOf(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any((r) => r.departmentId == deptId);
  }

  /// Admin cannot post to department channels — only DR/ADR leads or
  /// department council members explicitly granted [canPostDeptNotices].
  bool canPostToDept(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.canPostToDeptNotices,
    );
  }

  /// True for general/custom Department Council posts beyond DR/ADR, CR/ACR,
  /// TnP, and Sports (e.g. Technical Secretary, Cultural Secretary).
  bool get isGeneralDeptCouncilMember =>
      deptCouncilRoles.any((r) => r.isOtherDeptPost);

  /// True if the user can open the Department Notices dashboard:
  ///   • Any general/custom dept council member (e.g. Tech Sec, Cultural Sec), OR
  ///   • Any non-lead member (CR, ACR, TnP, Sports) explicitly granted Dept Notices rights.
  bool get canOpenDeptNoticesDashboard => deptCouncilRoles.any(
        (r) => !r.isLead && (r.isOtherDeptPost || r.canPostDeptNotices),
      );

  /// Admin CAN manage dept council assignments — they assign DRs/ADRs from
  /// the admin console. This is the one place admin needs a bypass.
  bool canManageDeptCouncilOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isLead && r.canManageMembers,
    );
  }

  // ── CR helpers ──────────────────────────────────────────────────────────────
  // Admin cannot post to class channels — only the actual CR of that class.

  bool isCrOf(String? classId) {
    if (classId == null) return false;
    if (deptCouncilRoles.any((r) => r.isClassLead && r.classId == classId)) {
      return true;
    }
    return roles.any(
      (r) => r.role == AppRole.classRep && r.scopeId == classId,
    );
  }

  bool get canReviewSections =>
      deptCouncilRoles.any((r) => r.isCr && r.classId != null) ||
      roles.any((r) => r.role == AppRole.classRep && r.scopeId != null);

  bool get isCr =>
      deptCouncilRoles.any((r) => r.isClassLead) ||
      roles.any((r) => r.role == AppRole.classRep);

  // ── TNP Rep helpers ─────────────────────────────────────────────────────────

  bool isTnpRepOf(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isTnpRep && r.canPost,
    );
  }

  bool get isTnpRep =>
      deptCouncilRoles.any((r) => r.isTnpRep && r.canPost);

  // ── Sports Secretary helpers ────────────────────────────────────────────────

  bool isSportsSecOf(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isSportsSec && r.canPost,
    );
  }

  bool get isSportsSec =>
      deptCouncilRoles.any((r) => r.isSportsSec && r.canPost);

  // ── Club helpers ────────────────────────────────────────────────────────────
  // Admin does NOT get club head / posting / management rights.
  // Club operations are for club heads and their delegated members only.

  bool isClubMemberOf(String? clubId) {
    if (clubId == null) return false;
    if (clubRoles.any((m) => m.clubId == clubId)) return true;
    return roles.any(
      (r) => r.role == AppRole.clubMember && r.scopeId == clubId,
    );
  }

  bool isClubHeadOf(String? clubId) {
    if (clubId == null) return false;
    // Admin is NOT treated as a club head — club operations are self-governed.
    // Admin manages clubs structurally (activate/deactivate, assign heads)
    // from the admin console, not by acting as a head inside a club.
    return clubRoles.any((m) => m.clubId == clubId && m.isHead);
  }

  /// True if the user is a core member (not head) of this club.
  bool isClubCoreMemberOf(String? clubId) {
    if (clubId == null) return false;
    return clubRoles.any((m) => m.clubId == clubId && m.isCoreMember);
  }

  bool get isClubHeadAnywhere => clubRoles.any((m) => m.isHead);

  List<String> get clubsLedBy =>
      clubRoles.where((m) => m.isHead).map((m) => m.clubId).toList();

  List<String> get managedClubIds => [...clubsLedBy, ...coreManagedClubIds];

  List<String> get coreManagedClubIds =>
      clubRoles.where((m) => m.isCoreMember && m.canManageMembers)
          .map((m) => m.clubId).toList();

  bool canPostToClub(String? clubId) {
    if (clubId == null) return false;
    return clubRoles.any((m) => m.clubId == clubId && m.canPost);
  }

  bool canManageClubMembersOf(String? clubId) {
    if (clubId == null) return false;
    return clubRoles.any((m) => m.clubId == clubId && m.canManageMembers);
  }

  // ── Campus feed helpers ─────────────────────────────────────────────────────
  // Only SC members auto-approve campus posts. Admin does not.

  bool get isTrustedCampusPoster => isCouncilMember;

  // ── Adoption tracking helpers ───────────────────────────────────────────────
  // Admin CAN see all adoption data from the admin console.

  bool canTrackClassAdoption(String? classId) {
    if (isAdmin) return true;
    if (classId == null) return false;
    if (isCrOf(classId)) return true;
    if (roles.any((r) =>
        r.role == AppRole.classDr &&
        (r.scopeId == classId || r.scopeId == null))) {
      return true;
    }
    return isDeptCouncilLead;
  }

  bool get canTrackAdoption =>
      isAdmin ||
      isDeptCouncilLead ||
      isCr ||
      roles.any((r) => r.role == AppRole.classDr || r.role == AppRole.classRep);

  // ── Deprecated shims ────────────────────────────────────────────────────────

  bool isClassRepOf(String? classId) => isCrOf(classId);

  bool isClassDrOf(String? classId) {
    if (classId == null) return false;
    if (roles.any((r) =>
        r.role == AppRole.classDr &&
        (r.scopeId == classId || r.scopeId == null))) {
      return true;
    }
    return isDeptCouncilLead;
  }

  bool get isSportsSecretary =>
      roles.any((r) => r.role == AppRole.sportsSecretary) ||
      deptCouncilRoles.any((r) => r.isSportsSec && r.canPost);

  // ── Display ─────────────────────────────────────────────────────────────────

  bool get hasAnyElevatedRole =>
      roles.any((r) => r.role != AppRole.student) ||
      deptCouncilRoles.isNotEmpty ||
      clubRoles.any((m) => m.isHead || m.canPost || m.canManageMembers);

  String get primaryRoleModeLabel {
    if (isAdmin) return 'Admin Mode';
    if (isCouncilMember) return 'Council Mode';
    if (isDeptCouncilLead) return 'DR Mode';
    if (isCr) return 'CR Mode';
    if (isTnpRep) return 'TnP Mode';
    if (isSportsSec) return 'Sports Mode';
    if (isGeneralDeptCouncilMember) return 'Dept Council Mode';
    if (isStudentMentor) return 'Mentor Mode';
    if (isClubHeadAnywhere) return 'Club Head Mode';
    if (clubRoles.any((m) => m.canPost || m.canManageMembers)) {
      return 'Club Mode';
    }
    if (roles.any((r) => r.role == AppRole.clubMember)) return 'Club Mode';
    return 'Role Mode';
  }

  List<String> get roleNames {
    final names = <String>{};
    for (final r in roles) {
      names.add(r.role.displayName);
    }
    for (final d in deptCouncilRoles) {
      names.add(d.displayPost);
    }
    for (final c in clubRoles) {
      if (c.isHead || c.canPost || c.canManageMembers) {
        names.add('${c.displayRole} (Club)');
      }
    }
    return names.toList();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Providers
// ─────────────────────────────────────────────────────────────────────────────

/// Fetches the current user's roles directly from the DB (one-shot query).
/// Used by the polling fallback inside [currentUserRolesProvider].
Future<UserRolesState> _fetchRolesOnce(
    SupabaseClient supabase, String userId) async {
  Object? failure;
  Future<List<T>> safeQuery<T>(
    Future<List<dynamic>> query,
    T Function(Map<String, dynamic>) mapper,
  ) async {
    try {
      final rows = await query;
      return rows.map((e) => mapper(e as Map<String, dynamic>)).toList();
    } catch (error) {
      failure ??= error;
      return <T>[];
    }
  }

  final results = await Future.wait([
    safeQuery<UserRoleModel>(
      supabase.from('user_roles').select().eq('user_id', userId),
      UserRoleModel.fromJson,
    ),
    safeQuery<DeptCouncilMemberModel>(
      supabase
          .from('department_council_members')
          .select()
          .eq('user_id', userId),
      DeptCouncilMemberModel.fromJson,
    ),
    safeQuery<ClubMemberModel>(
      supabase.from('club_members').select().eq('user_id', userId),
      ClubMemberModel.fromJson,
    ),
  ]);

  // Keep confirmed appointments available when another role source fails.
  // Never treat an incomplete, empty response as confirmed student access.
  final error = failure;
  if (error != null && results.every((rows) => rows.isEmpty)) {
    throw error;
  }

  return UserRolesState(
    roles: results[0] as List<UserRoleModel>,
    deptCouncilRoles: results[1] as List<DeptCouncilMemberModel>,
    clubRoles: results[2] as List<ClubMemberModel>,
  );
}

/// Streams the current user's complete role state.
///
/// Combines two sources so a revoked role is reflected quickly regardless of
/// Realtime availability:
///   1. Supabase Realtime `.stream()` — fires instantly when Realtime is
///      enabled on user_roles / department_council_members.
///   2. A 30-second polling fallback — catches revocations even when Realtime
///      is down or the subscription missed an event.
///
/// In dev mode, returns a fake state driven by [devRoleProvider].
final currentUserRolesProvider = StreamProvider<UserRolesState>((ref) {
  if (ref.watch(devModeProvider)) {
    final devRole = ref.watch(devRoleProvider);
    return Stream.value(devRolesStateFor(devRole));
  }

  final supabase = ref.watch(supabaseClientProvider);
  final user = ref.watch(currentUserProvider);

  if (user == null) {
    return Stream.value(const UserRolesState.empty());
  }

  // ── Immediate REST snapshot so roles load instantly before Realtime emits ──
  final initialStream = Stream.fromFuture(_fetchRolesOnce(supabase, user.id));

  // ── Realtime streams (fire instantly when Realtime is enabled) ────────────
  final rolesStream = supabase
      .from('user_roles')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) => data.map(UserRoleModel.fromJson).toList())
      .handleError((_) {});

  final deptStream = supabase
      .from('department_council_members')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) => data.map(DeptCouncilMemberModel.fromJson).toList())
      .handleError((_) {});

  final clubStream = supabase
      .from('club_members')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) => data
          .map((e) => ClubMemberModel.fromJson(e))
          .toList())
      .handleError((_) {});

  final realtimeStream = _combineLatest3(
    rolesStream,
    deptStream,
    clubStream,
    (roles, deptRoles, clubRoles) => UserRolesState(
      roles: roles,
      deptCouncilRoles: deptRoles,
      clubRoles: clubRoles,
    ),
  );

  // ── Polling stream (30-second fallback, catches missed Realtime events) ───
  final pollStream = Stream<int>.periodic(
    const Duration(seconds: 30),
    (i) => i,
  ).asyncMap((_) => _fetchRolesOnce(supabase, user.id));

  // ── Merge: whichever fires first wins each emission ───────────────────────
  return _mergeStreams([initialStream, realtimeStream, pollStream]);
});

/// Unmasked underlying roles of the signed-in user (never hidden by
/// [studentViewModeProvider]). Used only for the top-bar dashboard switcher
/// pill in `AppShell` so an appointed student can always enter their dashboard.
final rawUserRolesProvider = Provider<AsyncValue<UserRolesState>>((ref) {
  if (ref.watch(devModeProvider)) {
    return AsyncValue.data(
      devRolesStateFor(
        ref.watch(devRoleProvider),
        scPhotoUrl: ref.watch(devScPhotoUrlProvider),
      ),
    );
  }
  return ref.watch(currentUserRolesProvider);
});

/// Local UI toggle allowing a role holder (CR, DR, SC, etc.) to temporarily
/// view the app as a normal student without modifying any DB permissions.
final studentViewModeProvider = StateProvider<bool>((ref) => false);

/// True when the user is in Club Head mode — only club-related navigation
/// is shown; Academics, Home, Lost & Found, and Sports tabs are hidden.
/// Setting [studentViewModeProvider] to true automatically clears this.
final clubHeadViewModeProvider = StateProvider<bool>((ref) => false);

/// Which club role is currently active inside [clubHeadViewModeProvider].
/// 'head' = club head view, 'core' = core member view, '' = neither.
final activeClubRoleTypeProvider = StateProvider<String>((ref) => '');

/// Which dashboard the user explicitly chose when they have multiple roles.
/// Null means they haven't chosen yet — the router will send them to the
/// role picker if they hold more than one elevated role.
final activeDashboardProvider = StateProvider<String?>((ref) => null);

/// Counts distinct elevated role dashboards held in [rolesState].
bool hasMultipleDashboardsFor(UserRolesState rolesState) {
  var count = 0;
  if (rolesState.isAdmin) count++;
  if (rolesState.isCouncilMember) count++;
  if (rolesState.isCr) count++;
  if (rolesState.isDeptCouncilLead) count++;
  if (rolesState.canOpenDeptNoticesDashboard) count++;
  if (rolesState.isTnpRep) count++;
  if (rolesState.isSportsSec) count++;
  if (rolesState.isStudentMentor) count++;
  if (rolesState.isClubHeadAnywhere) count++;
  if (rolesState.coreManagedClubIds.isNotEmpty) count++;
  return count > 1;
}

/// True when the current user holds more than one elevated role that maps
/// to a distinct dashboard — meaning the router should show the role picker
/// rather than auto-redirecting.
final hasMultipleDashboardsProvider = Provider<bool>((ref) {
  final rolesState = ref.watch(currentUserRolesProvider).asData?.value;
  if (rolesState == null) return false;
  return hasMultipleDashboardsFor(rolesState);
});

/// Active roles used by UI, navigation guards, and permission providers.
/// When [studentViewModeProvider] is true, masks elevated roles down to a
/// plain `AppRole.student` state while keeping [currentUserRolesProvider] intact.
final effectiveUserRolesProvider = Provider<AsyncValue<UserRolesState>>((ref) {
  final isStudentView = ref.watch(studentViewModeProvider);
  if (ref.watch(devModeProvider)) {
    return AsyncValue.data(
      devRolesStateFor(
        isStudentView ? DevPreviewRole.student : ref.watch(devRoleProvider),
        scPhotoUrl: ref.watch(devScPhotoUrlProvider),
      ),
    );
  }
  final rawAsync = ref.watch(currentUserRolesProvider);
  if (!isStudentView) return rawAsync;

  final userId = ref.watch(currentUserProvider)?.id ?? 'student-view';
  return rawAsync.whenData(
    (_) => UserRolesState(
      roles: [
        UserRoleModel(
          id: 'student-view-mode',
          userId: userId,
          role: AppRole.student,
        ),
      ],
      deptCouncilRoles: const [],
      clubRoles: const [],
    ),
  );
});

/// Merges multiple streams, emitting whenever any of them emits.
Stream<T> _mergeStreams<T>(List<Stream<T>> streams) async* {
  final controller = StreamController<T>();
  final subscriptions = <StreamSubscription<T>>[];

  for (final s in streams) {
    subscriptions.add(s.listen(
      controller.add,
      onError: controller.addError,
    ));
  }

  try {
    yield* controller.stream;
  } finally {
    for (final sub in subscriptions) {
      await sub.cancel();
    }
    await controller.close();
  }
}

Stream<R> _combineLatest3<A, B, C, R>(
  Stream<A> streamA,
  Stream<B> streamB,
  Stream<C> streamC,
  R Function(A, B, C) combiner,
) async* {
  A? latestA;
  B? latestB;
  C? latestC;

  await for (final _ in Stream<void>.multi((controller) {
    final subA = streamA.listen(
      (a) { latestA = a; controller.add(null); },
      onError: controller.addError,
    );
    final subB = streamB.listen(
      (b) { latestB = b; controller.add(null); },
      onError: controller.addError,
    );
    final subC = streamC.listen(
      (c) { latestC = c; controller.add(null); },
      onError: controller.addError,
    );
    controller.onCancel = () async {
      await Future.wait([subA.cancel(), subB.cancel(), subC.cancel()]);
    };
  })) {
    if (latestA != null && latestB != null && latestC != null) {
      yield combiner(latestA as A, latestB as B, latestC as C);
    }
  }
}
