import '../../posts/feed_terms.dart';
import 'dart:async';
import '../../../core/supabase/supabase_client.dart';
import 'academic_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/domain/club_member_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../domain/club_model.dart';
import '../domain/group_post_model.dart';
import 'communities_repository.dart';

/// Selected department IDs when a dept council member serves multiple depts.
final selectedDeptNoticesDeptIdProvider = StateProvider<String?>((ref) => null);
final selectedTnpDeptIdProvider = StateProvider<String?>((ref) => null);
final selectedSportsDeptIdProvider = StateProvider<String?>((ref) => null);

/// Maps `departmentId -> departmentCode` for multi-department switchers.
final departmentCodeMapProvider =
    FutureProvider<Map<String, String>>((ref) async {
  final isDev = ref.watch(devModeProvider);
  if (isDev) {
    return {for (final d in devDepartments) d.id: d.code};
  }
  try {
    final rows = await ref
        .watch(supabaseClientProvider)
        .from('departments')
        .select('id, code');
    return {
      for (final row in (rows as List))
        if (row['id'] is String && row['code'] is String)
          row['id'] as String: row['code'] as String,
    };
  } catch (_) {
    final profileDept =
        ref.watch(currentProfileProvider).valueOrNull?.department;
    if (profileDept != null) {
      return {profileDept.id: profileDept.code};
    }
    return const {};
  }
});

// --- Dev fixtures & local overrides -------------------------------------------

final deletedDevGroupIdsProvider = StateProvider<Set<String>>((_) => {});

final devGroupPostsProvider =
    StateProvider<List<GroupPostModel>>((ref) => const []);

final devClubOverridesProvider =
    StateProvider<Map<String, ClubModel>>((ref) => const {});

/// In-memory club roster for dev mode (Manage Club screen).
final devClubMembersProvider = StateProvider<List<ClubMemberModel>>((ref) => [
      const ClubMemberModel(
        id: 'dev-cm-1',
        clubId: 'club-acm',
        userId: 'dev-user-001',
        role: 'head',
        canPost: true,
        canManageMembers: true,
        fullName: 'VNIT Test Student',
        rollNo: 'BT22CSE099',
        email: 'testuser@students.vnit.ac.in',
      ),
      const ClubMemberModel(
        id: 'dev-cm-2',
        clubId: 'club-acm',
        userId: 'dev-user-002',
        role: 'core_member',
        canPost: true,
        canManageMembers: true,
        fullName: 'Student 01',
        rollNo: 'BT22CSE010',
        email: 'student01@example.com',
      ),
      const ClubMemberModel(
        id: 'dev-cm-3',
        clubId: 'club-acm',
        userId: 'dev-user-003',
        role: 'member',
        canPost: false,
        fullName: 'Student 02',
        rollNo: 'BT23CSE022',
        email: 'student02@example.com',
      ),
    ]);

const _devClubs = [
  ClubModel(
    id: 'club-acm',
    category: 'Technical',
    name: 'Club A',
    description: 'Advancing computing as a science & profession at VNIT.',
    instagramUrl: 'https://www.instagram.com/example_club_a/',
    status: 'active',
    headName: 'Student 01',
    memberCount: 78,
    isFollowing: true,
  ),
  ClubModel(
    id: 'club-ieee',
    category: 'Technical',
    name: 'Club B',
    description: 'Empowering engineers to drive innovation.',
    status: 'active',
    headName: 'Student 02',
    memberCount: 55,
    isFollowing: false,
  ),
  ClubModel(
    id: 'club-lit',
    category: 'Literary',
    name: 'Club C',
    description: 'Celebrating literature, debates and creative writing.',
    status: 'active',
    headName: 'Student 03',
    memberCount: 42,
    isFollowing: false,
  ),
  ClubModel(
    id: 'club-music',
    category: 'Cultural',
    name: 'Club D',
    description: 'The heartbeat of VNIT – classical, western and fusion.',
    status: 'active',
    headName: 'Student 04',
    memberCount: 61,
    isFollowing: true,
  ),
];

DateTime _ago(int hours) => DateTime.now().subtract(Duration(hours: hours));

final _devPosts = [
  GroupPostModel(
    id: 'p1',
    authorId: 'dev-user-001',
    groupType: GroupType.classGroup,
    classId: 'cls-cse-3a',
    title: 'Mid-Term Timetable & Lab Notice',
    body:
        'Mid-term timetable released! Check the attached PDF or ERP portal at https://erp.vnit.ac.in. Labs will start 30 min late tomorrow.',
    attachments: const [
      PostAttachment(
        name: 'CSE_3A_MidTerm_Timetable.pdf',
        url: 'https://vnit.ac.in',
        mimeType: 'application/pdf',
        sizeBytes: 248320,
      ),
    ],
    links: const [
      PostLink(url: 'https://erp.vnit.ac.in', label: 'VNIT ERP Portal'),
    ],
    isApproved: true,
    createdAt: _ago(2),
    authorName: 'VNIT Test Student',
    authorRole: 'CR',
  ),
  GroupPostModel(
    id: 'p2',
    authorId: 'dev-user-001',
    groupType: GroupType.classGroup,
    classId: 'cls-cse-3a',
    title: 'Assignment Submission Reminder',
    body:
        'DSA Assignment 3 is due this Friday at 5 PM. Submit through the course portal. No late submissions accepted.',
    links: const [
      PostLink(
          url: 'https://classroom.google.com', label: 'Course Submission Link'),
    ],
    isApproved: true,
    createdAt: _ago(18),
    authorName: 'VNIT Test Student',
    authorRole: 'CR',
  ),
  GroupPostModel(
    id: 'p3',
    authorId: 'dev-user-001',
    groupType: GroupType.department,
    departmentId: 'dept-cse',
    title: 'Tech Fest – Open for Registration',
    body:
        'CSE Department Annual Tech Fest registrations are now open. Visit the council booth in N-Block foyer.',
    isApproved: true,
    createdAt: _ago(5),
    authorName: 'VNIT Test Student',
    authorRole: 'DR',
  ),
  GroupPostModel(
    id: 'p4',
    authorId: 'dev-user-001',
    groupType: GroupType.tnp,
    departmentId: 'dept-cse',
    body:
        'Microsoft campus recruitment: pre-placement talk on 22 Oct at 10 AM, LT-1. Eligible: 7+ CGPA, No active backlogs.',
    isApproved: true,
    createdAt: _ago(1),
    authorName: 'VNIT Test Student',
    authorRole: 'T&P Representative',
  ),
  GroupPostModel(
    id: 'p5',
    authorId: 'dev-user-001',
    groupType: GroupType.tnp,
    departmentId: 'dept-cse',
    title: 'Resume Workshop',
    body:
        'Resume writing workshop by alumni on 25 Oct, 2 PM, Seminar Hall. Register on the TNP portal.',
    isApproved: true,
    createdAt: _ago(28),
    authorName: 'VNIT Test Student',
    authorRole: 'T&P Representative',
  ),
  GroupPostModel(
    id: 'p6',
    authorId: 'dev-user-001',
    groupType: GroupType.sports,
    departmentId: 'dept-cse',
    title: 'Football Inter-Department Trials',
    body:
        'Trials for inter-department football championship on Sat 19 Oct, 6 AM at the main ground. Report in proper kit.',
    isApproved: true,
    createdAt: _ago(10),
    authorName: 'VNIT Test Student',
    authorRole: 'Sports Secretary',
  ),
  GroupPostModel(
    id: 'p7',
    authorId: 'dev-user-001',
    groupType: GroupType.sports,
    departmentId: 'dept-cse',
    title: 'Inter-NIT Badminton – Team Selected',
    body:
        'Congratulations to the selected players for Inter-NIT Badminton. Full list on the sports notice board.',
    isApproved: true,
    createdAt: _ago(36),
    authorName: 'VNIT Test Student',
    authorRole: 'Sports Secretary',
  ),
  GroupPostModel(
    id: 'p8',
    authorId: 'dev-user-001',
    groupType: GroupType.intramural,
    title: '1st Year Cricket Tournament',
    body:
        'Intra-batch cricket tournament starts 21 Oct. Register your team of 11 with the sports room by 20 Oct evening.',
    isApproved: true,
    createdAt: _ago(4),
    authorName: 'VNIT Test Student',
    authorRole: 'Admin',
  ),
  GroupPostModel(
    id: 'p9',
    authorId: 'dev-user-001',
    groupType: GroupType.club,
    clubId: 'club-acm',
    title: 'Hackathon – Sign Up Now',
    body:
        'Hackathon registrations are open! 24-hour hackathon on 2 Nov. Teams of 3–4. Prizes worth ₹50,000.',
    links: const [
      PostLink(url: 'https://example.com/hackathon', label: 'Register Team'),
    ],
    isApproved: true,
    createdAt: _ago(6),
    authorName: 'Student 01',
    authorRole: 'Club Head',
  ),
];

// --- Club providers -----------------------------------------------------------

final clubsListProvider = FutureProvider<List<ClubModel>>((ref) async {
  ref.watch(currentUserProvider);
  if (ref.watch(devModeProvider)) {
    final overrides = ref.watch(devClubOverridesProvider);
    final clubs = _devClubs.map((c) => overrides[c.id] ?? c).toList()
      ..sort((a, b) => ClubModel.compareNames(a.name, b.name));
    return clubs;
  }
  final repo = ref.watch(communitiesRepositoryProvider);
  final clubs = await repo.getClubs();
  final followedIds = await repo.getFollowedClubIds();
  return clubs
      .map((c) => c.copyWith(isFollowing: followedIds.contains(c.id)))
      .toList()
    ..sort((a, b) => ClubModel.compareNames(a.name, b.name));
});

Future<void> updateClubFollow(WidgetRef ref, ClubModel club, bool follow) async {
  if (ref.read(devModeProvider)) {
    ref.read(devClubOverridesProvider.notifier).update((clubs) =>
      {...clubs, club.id: club.copyWith(isFollowing: follow)});
    return;
  }
  final scope = ProviderScope.containerOf(ref.context, listen: false);
  final repo = ref.read(communitiesRepositoryProvider);
  if (follow) {
    await repo.followClub(club.id);
  } else {
    await repo.unfollowClub(club.id);
  }
  scope.invalidate(clubFollowedIdsProvider);
  scope.invalidate(clubsListProvider);
}

final clubFollowedIdsProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(currentUserProvider);
  if (ref.watch(devModeProvider)) {
    final clubs = await ref.watch(clubsListProvider.future);
    return clubs.where((c) => c.isFollowing).map((c) => c.id).toSet();
  }
  return ref.watch(communitiesRepositoryProvider).getFollowedClubIds();
});

// --- Group post providers -----------------------------------------------------

// The source list changes on a realtime event, refreshing an active search.
// Auto-dispose also prevents an old query from replacing a newer one.
typedef GroupSearch = ({
  GroupType type,
  String? scope,
  int? year,
  String query,
  List<GroupPostModel> source
});
final groupSearchProvider = FutureProvider.autoDispose
    .family<List<GroupPostModel>, GroupSearch>((ref, search) async {
  if (ref.watch(devModeProvider)) {
    return search.source.where(FeedTerms(search.query).group).toList();
  }
  if (ref.watch(currentUserProvider) == null) return [];
  var cancelled = false;
  ref.onDispose(() => cancelled = true);
  return ref.watch(communitiesRepositoryProvider).searchPosts(
        query: search.query,
        type: search.type,
        scope: search.scope,
        year: search.year,
        cancelled: () => cancelled,
      );
});

List<GroupPostModel> _devFilteredPosts(
  Ref ref,
  bool Function(GroupPostModel) predicate,
) {
  final added = ref.watch(devGroupPostsProvider);
  final deleted = ref.watch(deletedDevGroupIdsProvider);
  return [...added, ..._devPosts]
      .where((post) => !deleted.contains(post.id) && predicate(post))
      .toList();
}

Stream<List<GroupPostModel>> _recent(Ref ref, String channel, String scope,
    Stream<List<GroupPostModel>> source) {
  final uid = ref.watch(currentUserProvider)?.id;
  if (uid == null) return Stream.value([]);
  return source.map((rows) {
    if (ref.read(currentUserProvider)?.id == uid) {
      unawaited(AcademicCache.save(uid, channel, scope, rows));
    }
    return rows;
  });
}

final classPostsProvider =
    StreamProvider.family<List<GroupPostModel>, String?>((ref, classId) {
  if (ref.watch(devModeProvider)) {
    return Stream.value(
        _devFilteredPosts(ref, (p) => p.groupType == GroupType.classGroup));
  }
  if (classId == null) return Stream.value([]);
  return _recent(ref, 'class', classId,
      ref.watch(communitiesRepositoryProvider).watchClassPosts(classId));
});

final departmentPostsProvider =
    StreamProvider.family<List<GroupPostModel>, String?>((ref, deptId) {
  if (ref.watch(devModeProvider)) {
    return Stream.value(
        _devFilteredPosts(ref, (p) => p.groupType == GroupType.department));
  }
  if (deptId == null) return Stream.value([]);
  return _recent(ref, 'department', deptId,
      ref.watch(communitiesRepositoryProvider).watchDepartmentPosts(deptId));
});

final tnpPostsProvider =
    StreamProvider.family<List<GroupPostModel>, String?>((ref, departmentId) {
  if (departmentId == null) return Stream.value(<GroupPostModel>[]);
  if (ref.watch(devModeProvider)) {
    return Stream.value(
      _devFilteredPosts(
        ref,
        (p) => p.groupType == GroupType.tnp && p.departmentId == departmentId,
      ),
    );
  }
  return _recent(ref, 'tnp', departmentId,
      ref.watch(communitiesRepositoryProvider).watchTnpPosts(departmentId));
});

final sportsPostsProvider =
    StreamProvider.family<List<GroupPostModel>, String?>((ref, departmentId) {
  if (departmentId == null) return Stream.value(<GroupPostModel>[]);
  if (ref.watch(devModeProvider)) {
    return Stream.value(
      _devFilteredPosts(
        ref,
        (p) =>
            p.groupType == GroupType.sports && p.departmentId == departmentId,
      ),
    );
  }
  return ref
      .watch(communitiesRepositoryProvider)
      .watchSportsPosts(departmentId);
});

final intramuralPostsProvider = StreamProvider<List<GroupPostModel>>((ref) {
  if (ref.watch(devModeProvider)) {
    return Stream.value(
        _devFilteredPosts(ref, (p) => p.groupType == GroupType.intramural));
  }
  return ref.watch(communitiesRepositoryProvider).watchIntramuralPosts();
});

final clubPostsProvider =
    StreamProvider.family<List<GroupPostModel>, String>((ref, clubId) {
  if (ref.watch(devModeProvider)) {
    return Stream.value(_devFilteredPosts(
      ref,
      (p) => p.groupType == GroupType.club && p.clubId == clubId,
    ));
  }
  return ref.watch(communitiesRepositoryProvider).watchClubPosts(clubId);
});

// --- Can-post providers -------------------------------------------------------
// All checks are resolved from local UserRolesState (live Realtime stream) —
// no async RPC call needed. This is faster and consistent with the DB state.
//
// Governance rule (matches DB RLS / can_post_to_group function):
//   club        → club member with can_post = true (checked via RPC, club_members table)
//   class       → CR of that class (dept_council_members post='cr' OR user_roles year-1)
//   department  → general dept council posters, excluding TNP/Sports-only reps
//   tnp         → TNP Rep of the feed's dept (post='tnp_rep', can_post = true)
//   sports      → Sports Sec of the feed's dept (post='sports_secretary', can_post = true)
//   intramural  → Admin only for now (dept Sports Sec posts in their dept feed)
//
// SC is intentionally excluded from all group-channel checks.
// SC governs the common campus feed (posts table) only.

/// Can the current user post to their own class's group feed?
/// True for: CR of that class (year 2–5 via dept council, year 1 via user_roles).
final canPostClassProvider = Provider<bool>((ref) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (rolesState == null || profile == null) return false;
  return rolesState.isCrOf(profile.classId);
});

/// Can the current user post to their department's group feed?
/// True for: DR/ADR leads, or any dept council member with can_post_dept_notices = true.
final canPostDeptProvider = Provider<bool>((ref) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (rolesState == null) return false;
  final deptId = profile?.departmentId ??
      rolesState.deptCouncilRoles
          .where((r) => r.canPostToDeptNotices)
          .firstOrNull
          ?.departmentId ??
      rolesState.deptCouncilRoles.firstOrNull?.departmentId;
  return rolesState.canPostToDept(deptId);
});

/// Can the current user post to this department's TNP channel?
final canPostTnpProvider = Provider.family<bool, String?>((ref, departmentId) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  if (rolesState == null || departmentId == null) return false;
  return rolesState.isAdmin || rolesState.isTnpRepOf(departmentId);
});

/// Can the current user post to this department's sports channel?
final canPostSportsProvider =
    Provider.family<bool, String?>((ref, departmentId) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  if (rolesState == null || departmentId == null) return false;
  return rolesState.isAdmin || rolesState.isSportsSecOf(departmentId);
});

/// Can the current user post to the campus-wide intramural channel?
/// Restricted from department Sports Secretaries for now.
final canPostIntramuralProvider = Provider<bool>((ref) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  if (rolesState == null) return false;
  return rolesState.isAdmin;
});

/// Can the current user post to a specific club's feed?
/// Resolved from the live UserRolesState (club_members Realtime stream) —
/// matches the DB `can_post_to_group('club')` rule: admin, or a club_members
/// row with can_post = true.
final canPostClubProvider = Provider.family<bool, String>((ref, clubId) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  return rolesState?.canPostToClub(clubId) ?? false;
});

/// Can the current user manage (add/remove/promote) members of this club?
/// The club head can manage the roster. Delegated core members can add followers.
final canManageClubProvider = Provider.family<bool, String>((ref, clubId) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  if (rolesState == null) return false;
  return rolesState.managedClubIds.contains(clubId);
});

/// True when the current user is specifically the club head (or admin) —
/// not just a delegated core member. Used to gate head-only actions
/// (promote/demote, remove, change flags).
final isClubHeadProvider = Provider.family<bool, String>((ref, clubId) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  return rolesState?.isClubHeadOf(clubId) ?? false;
});

final isClubCoreMemberManagerProvider =
    Provider.family<bool, String>((ref, clubId) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  return rolesState?.coreManagedClubIds.contains(clubId) ?? false;
});

/// The roster of a club, with profile info. Live in dev mode.
final clubMembersProvider =
    FutureProvider.family<List<ClubMemberModel>, String>((ref, clubId) async {
  if (ref.watch(devModeProvider)) {
    return ref
        .watch(devClubMembersProvider)
        .where((m) => m.clubId == clubId)
        .toList();
  }
  final members =
      await ref.watch(communitiesRepositoryProvider).getClubMembers(clubId);
  return members;
});

/// Member count + follower count for a club. Used by the Manage Club stats card.
final clubStatsProvider =
    FutureProvider.family<({int members, int followers}), String>(
        (ref, clubId) async {
  if (ref.watch(devModeProvider)) {
    final members = ref
        .watch(devClubMembersProvider)
        .where((m) => m.clubId == clubId)
        .length;
    // Dev followers: Club A has 2 seeded follows + a few extras for the add sheet.
    const devFollowers = 5;
    return (members: members, followers: devFollowers);
  }
  return ref.watch(communitiesRepositoryProvider).getClubStats(clubId);
});
