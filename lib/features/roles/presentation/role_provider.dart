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
  clubHead,
  councilMember,
  admin;

  String get label {
    switch (this) {
      case DevPreviewRole.student:       return 'Student';
      case DevPreviewRole.cr:            return 'CR  (Class Rep)';
      case DevPreviewRole.dr:            return 'DR  (Dept Rep)';
      case DevPreviewRole.clubHead:      return 'Club Head';
      case DevPreviewRole.councilMember: return 'Student Council';
      case DevPreviewRole.admin:         return 'Admin';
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

/// Builds a fake [UserRolesState] matching the chosen [DevPreviewRole].
/// Uses the same fake IDs that dev fixtures already reference throughout the app.
UserRolesState devRolesStateFor(DevPreviewRole role) {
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
            canManageMembers: true,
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
      return const UserRolesState(
        roles: [
          UserRoleModel(id: 'dev-r-1', userId: userId, role: AppRole.student),
          UserRoleModel(id: 'dev-r-3', userId: userId, role: AppRole.councilMember),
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

  /// Admin always passes every permission check (super-user), including
  /// institute-level role checks like [hasRole] and council membership.
  bool get isCouncilMember =>
      isAdmin || roles.any((r) => r.role == AppRole.councilMember);

  bool hasRole(AppRole role) {
    return isAdmin || roles.any((r) => r.role == role);
  }

  // ── Department-council helpers ──────────────────────────────────────────────

  bool isDrOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any((r) => r.departmentId == deptId && r.isDr);
  }

  bool isDeptCouncilLeadOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any((r) => r.departmentId == deptId && r.isLead);
  }

  bool get isDeptCouncilLead =>
      isAdmin || deptCouncilRoles.any((r) => r.isLead);

  bool isDeptCouncilMemberOf(String? deptId) {
    if (isAdmin) return true;
    if (deptId == null) return false;
    return deptCouncilRoles.any((r) => r.departmentId == deptId);
  }

  // Admin cannot post to department channels — only actual dept council members with can_post=true.
  bool canPostToDept(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any((r) => r.departmentId == deptId && r.canPost);
  }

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
    if (isAdmin) return true;
    if (deptCouncilRoles.any((r) => r.isCr && r.classId == classId)) return true;
    return roles.any(
      (r) => r.role == AppRole.classRep && r.scopeId == classId,
    );
  }

  bool get isCr =>
      deptCouncilRoles.any((r) => r.isCr) ||
      roles.any((r) => r.role == AppRole.classRep);

  // ── TNP Rep helpers ─────────────────────────────────────────────────────────

  // Admin cannot post to TNP channel — only actual TNP reps.
  bool isTnpRepOf(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isTnpRep && r.canPost,
    );
  }

  bool get isTnpRep =>
      deptCouncilRoles.any((r) => r.isTnpRep && r.canPost);

  // ── Sports Secretary helpers ────────────────────────────────────────────────

  // Admin cannot post to sports/intramural channels — only actual sports secretaries.
  bool isSportsSecOf(String? deptId) {
    if (deptId == null) return false;
    return deptCouncilRoles.any(
      (r) => r.departmentId == deptId && r.isSportsSec && r.canPost,
    );
  }

  bool get isSportsSec =>
      deptCouncilRoles.any((r) => r.isSportsSec && r.canPost);

  // ── Club helpers ────────────────────────────────────────────────────────────

  /// True if the user has any membership row in this club (any role), or is
  /// admin. Club *posting* rights are checked with [canPostToClub].
  bool isClubMemberOf(String? clubId) {
    if (isAdmin) return true;
    if (clubId == null) return false;
    if (clubRoles.any((m) => m.clubId == clubId)) return true;
    return roles.any(
      (r) => r.role == AppRole.clubMember && r.scopeId == clubId,
    );
  }

  /// True if the user is the head of this club (or admin).
  bool isClubHeadOf(String? clubId) {
    if (isAdmin) return true;
    if (clubId == null) return false;
    return clubRoles.any((m) => m.clubId == clubId && m.isHead);
  }

  /// True if the user heads at least one club.
  bool get isClubHeadAnywhere => isAdmin || clubRoles.any((m) => m.isHead);

  /// Club IDs the user leads as head.
  List<String> get clubsLedBy =>
      clubRoles.where((m) => m.isHead).map((m) => m.clubId).toList();

  /// Club IDs the user can manage (head or delegated core member).
  List<String> get managedClubIds =>
      clubRoles.where((m) => m.isHead || m.canManageMembers)
      .map((m) => m.clubId)
      .toList();

  /// Can the user publish to this club's group feed?
  /// Mirrors the DB `can_post_to_group('club')` rule: admin, or a
  /// club_members row with can_post = true.
  bool canPostToClub(String? clubId) {
    if (isAdmin) return true;
    if (clubId == null) return false;
    return clubRoles.any((m) => m.clubId == clubId && m.canPost);
  }

  /// Can the user add / remove members of this club?
  /// Head (or a member delegated `can_manage_members`), or admin.
  bool canManageClubMembersOf(String? clubId) {
    if (isAdmin) return true;
    if (clubId == null) return false;
    return clubRoles.any((m) => m.clubId == clubId && m.canManageMembers);
  }

  // ── Campus feed helpers ─────────────────────────────────────────────────────

  // Admin is not a trusted campus poster — only SC members are.
  bool get isTrustedCampusPoster => isCouncilMember;

  // ── Adoption tracking helpers ───────────────────────────────────────────────

  bool canTrackClassAdoption(String? classId) {
    if (isAdmin) return true;
    if (classId == null) return false;
    if (isCrOf(classId)) return true;
    if (roles.any((r) =>
        r.role == AppRole.classDr &&
        (r.scopeId == classId || r.scopeId == null))) return true;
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
    if (isAdmin) return true;
    if (classId == null) return false;
    if (roles.any((r) =>
        r.role == AppRole.classDr &&
        (r.scopeId == classId || r.scopeId == null))) return true;
    return isDeptCouncilLead;
  }

  bool get isSportsSecretary =>
      roles.any((r) => r.role == AppRole.sportsSecretary) ||
      deptCouncilRoles.any((r) => r.isSportsSec && r.canPost);

  // ── Display ─────────────────────────────────────────────────────────────────

  /// True if the user holds any official/elevated position beyond plain student.
  bool get hasAnyElevatedRole =>
      roles.any((r) => r.role != AppRole.student) ||
      deptCouncilRoles.isNotEmpty ||
      clubRoles.any((m) => m.isHead || m.canPost || m.canManageMembers);

  /// Friendly label for the user's primary role mode toggle.
  String get primaryRoleModeLabel {
    if (isAdmin) return 'Admin Mode';
    if (isCouncilMember) return 'Council Mode';
    if (isDeptCouncilLead) return 'DR Mode';
    if (isCr) return 'CR Mode';
    if (isTnpRep) return 'TnP Mode';
    if (isSportsSec) return 'Sports Mode';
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
  final results = await Future.wait([
    supabase
        .from('user_roles')
        .select()
        .eq('user_id', userId) as Future<List<dynamic>>,
    supabase
        .from('department_council_members')
        .select()
        .eq('user_id', userId) as Future<List<dynamic>>,
    supabase
        .from('club_members')
        .select()
        .eq('user_id', userId) as Future<List<dynamic>>,
  ]);
  final roles = results[0]
      .map((e) => UserRoleModel.fromJson(e as Map<String, dynamic>))
      .toList();
  final deptRoles = results[1]
      .map((e) => DeptCouncilMemberModel.fromJson(e as Map<String, dynamic>))
      .toList();
  final clubRoles = results[2]
      .map((e) => ClubMemberModel.fromJson(e as Map<String, dynamic>))
      .toList();
  return UserRolesState(
    roles: roles,
    deptCouncilRoles: deptRoles,
    clubRoles: clubRoles,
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

  // ── Realtime streams (fire instantly when Realtime is enabled) ────────────
  final rolesStream = supabase
      .from('user_roles')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) => data.map(UserRoleModel.fromJson).toList());

  final deptStream = supabase
      .from('department_council_members')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) => data.map(DeptCouncilMemberModel.fromJson).toList());

  final clubStream = supabase
      .from('club_members')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) => data.map(ClubMemberModel.fromJson).toList());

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
  return _mergeStreams([realtimeStream, pollStream]);
});

/// Local UI toggle allowing a role holder (CR, DR, SC, etc.) to temporarily
/// view the app as a normal student without modifying any DB permissions.
final studentViewModeProvider = StateProvider<bool>((ref) => false);

/// Active roles used by UI, navigation guards, and permission providers.
/// When [studentViewModeProvider] is true, masks elevated roles down to a
/// plain `AppRole.student` state while keeping [currentUserRolesProvider] intact.
final effectiveUserRolesProvider = Provider<AsyncValue<UserRolesState>>((ref) {
  final isStudentView = ref.watch(studentViewModeProvider);
  if (ref.watch(devModeProvider)) {
    return AsyncValue.data(
      devRolesStateFor(
        isStudentView ? DevPreviewRole.student : ref.watch(devRoleProvider),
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
    streamA.listen(
      (a) { latestA = a; controller.add(null); },
      onError: controller.addError,
    );
    streamB.listen(
      (b) { latestB = b; controller.add(null); },
      onError: controller.addError,
    );
    streamC.listen(
      (c) { latestC = c; controller.add(null); },
      onError: controller.addError,
    );
  })) {
    if (latestA != null && latestB != null && latestC != null) {
      yield combiner(latestA as A, latestB as B, latestC as C);
    }
  }
}
