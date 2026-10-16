import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import '../domain/club_model.dart';
import '../domain/group_post_model.dart';
import 'communities_repository.dart';

// --- Dev fixtures -------------------------------------------------------------

final _devClubs = [
  ClubModel(
    id: 'club-acm',
    name: 'ACM Student Chapter',
    description: 'Advancing computing as a science & profession at VNIT.',
    status: 'active',
    headName: 'Arjun Mehta',
    memberCount: 78,
    isFollowing: true,
  ),
  ClubModel(
    id: 'club-ieee',
    name: 'IEEE Student Branch',
    description: 'Empowering engineers to drive innovation.',
    status: 'active',
    headName: 'Priya Sharma',
    memberCount: 55,
    isFollowing: false,
  ),
  ClubModel(
    id: 'club-lit',
    name: 'Literary Club – Spandan',
    description: 'Celebrating literature, debates and creative writing.',
    status: 'active',
    headName: 'Rohan Gupta',
    memberCount: 42,
    isFollowing: false,
  ),
  ClubModel(
    id: 'club-music',
    name: 'Music Club – Sargam',
    description: 'The heartbeat of VNIT – classical, western and fusion.',
    status: 'active',
    headName: 'Sneha Rao',
    memberCount: 61,
    isFollowing: true,
  ),
];

DateTime _ago(int hours) =>
    DateTime.now().subtract(Duration(hours: hours));

final _devPosts = [
  GroupPostModel(
    id: 'p1',
    authorId: 'dev-user-001',
    groupType: GroupType.classGroup,
    classId: 'cls-cse-3a',
    body:
        'Mid-term timetable released! Check the notice board or download from ERP. Labs will start 30 min late tomorrow.',
    isApproved: true,
    createdAt: _ago(2),
    authorName: 'VNIT Test Student (CR)',
  ),
  GroupPostModel(
    id: 'p2',
    authorId: 'dev-user-001',
    groupType: GroupType.classGroup,
    classId: 'cls-cse-3a',
    title: 'Assignment Submission Reminder',
    body:
        'DSA Assignment 3 is due this Friday at 5 PM. Submit through the course portal. No late submissions accepted.',
    isApproved: true,
    createdAt: _ago(18),
    authorName: 'VNIT Test Student (CR)',
  ),
  GroupPostModel(
    id: 'p3',
    authorId: 'dev-user-001',
    groupType: GroupType.department,
    departmentId: 'dept-cse',
    title: 'Techvyom 2027 – Open for Registration',
    body:
        'CSE Department Annual Tech Fest registrations are now open. Visit the council booth in N-Block foyer.',
    isApproved: true,
    createdAt: _ago(5),
    authorName: 'Student Council – CSE',
  ),
  GroupPostModel(
    id: 'p4',
    authorId: 'dev-user-001',
    groupType: GroupType.tnp,
    body:
        'Microsoft campus recruitment: pre-placement talk on 22 Oct at 10 AM, LT-1. Eligible: 7+ CGPA, No active backlogs.',
    isApproved: true,
    createdAt: _ago(1),
    authorName: 'Training & Placement Cell',
  ),
  GroupPostModel(
    id: 'p5',
    authorId: 'dev-user-001',
    groupType: GroupType.tnp,
    title: 'Resume Workshop',
    body:
        'Resume writing workshop by alumni on 25 Oct, 2 PM, Seminar Hall. Register on the TNP portal.',
    isApproved: true,
    createdAt: _ago(28),
    authorName: 'Training & Placement Cell',
  ),
  GroupPostModel(
    id: 'p6',
    authorId: 'dev-user-001',
    groupType: GroupType.sports,
    title: 'Football Inter-Department Trials',
    body:
        'Trials for inter-department football championship on Sat 19 Oct, 6 AM at the main ground. Report in proper kit.',
    isApproved: true,
    createdAt: _ago(10),
    authorName: 'Sports Secretary',
  ),
  GroupPostModel(
    id: 'p7',
    authorId: 'dev-user-001',
    groupType: GroupType.sports,
    title: 'Inter-NIT Badminton – Team Selected',
    body:
        'Congratulations to the selected players for Inter-NIT Badminton. Full list on the sports notice board.',
    isApproved: true,
    createdAt: _ago(36),
    authorName: 'Sports Secretary',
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
    authorName: 'Sports Secretary',
  ),
  GroupPostModel(
    id: 'p9',
    authorId: 'dev-user-001',
    groupType: GroupType.club,
    clubId: 'club-acm',
    title: 'Hackathon – Sign Up Now',
    body:
        'ACM Hack 2027 registrations are open! 24-hour hackathon on 2 Nov. Teams of 3–4. Prizes worth ?50,000.',
    isApproved: true,
    createdAt: _ago(6),
    authorName: 'Arjun Mehta',
  ),
];

// --- Club providers -----------------------------------------------------------

final clubsListProvider = FutureProvider<List<ClubModel>>((ref) async {
  if (ref.watch(devModeProvider)) return _devClubs;
  final repo = ref.watch(communitiesRepositoryProvider);
  final clubs = await repo.getClubs();
  final followedIds = await repo.getFollowedClubIds();
  return clubs.map((c) => c.copyWith(isFollowing: followedIds.contains(c.id))).toList();
});

final clubFollowedIdsProvider = FutureProvider<Set<String>>((ref) async {
  if (ref.watch(devModeProvider)) return {'club-acm', 'club-music'};
  return ref.watch(communitiesRepositoryProvider).getFollowedClubIds();
});

// --- Group post providers -----------------------------------------------------

final classPostsProvider = FutureProvider.family<List<GroupPostModel>, String?>((ref, classId) async {
  if (ref.watch(devModeProvider)) {
    return _devPosts.where((p) => p.groupType == GroupType.classGroup).toList();
  }
  if (classId == null) return [];
  return ref.watch(communitiesRepositoryProvider).getClassPosts(classId);
});

final departmentPostsProvider = FutureProvider.family<List<GroupPostModel>, String?>((ref, deptId) async {
  if (ref.watch(devModeProvider)) {
    return _devPosts.where((p) => p.groupType == GroupType.department).toList();
  }
  if (deptId == null) return [];
  return ref.watch(communitiesRepositoryProvider).getDepartmentPosts(deptId);
});

final tnpPostsProvider = FutureProvider<List<GroupPostModel>>((ref) async {
  if (ref.watch(devModeProvider)) {
    return _devPosts.where((p) => p.groupType == GroupType.tnp).toList();
  }
  return ref.watch(communitiesRepositoryProvider).getTnpPosts();
});

final sportsPostsProvider = FutureProvider<List<GroupPostModel>>((ref) async {
  if (ref.watch(devModeProvider)) {
    return _devPosts.where((p) => p.groupType == GroupType.sports).toList();
  }
  return ref.watch(communitiesRepositoryProvider).getSportsPosts();
});

final intramuralPostsProvider = FutureProvider<List<GroupPostModel>>((ref) async {
  if (ref.watch(devModeProvider)) {
    return _devPosts.where((p) => p.groupType == GroupType.intramural).toList();
  }
  return ref.watch(communitiesRepositoryProvider).getIntramuralPosts();
});

final clubPostsProvider = FutureProvider.family<List<GroupPostModel>, String>((ref, clubId) async {
  if (ref.watch(devModeProvider)) {
    return _devPosts.where((p) => p.groupType == GroupType.club && p.clubId == clubId).toList();
  }
  return ref.watch(communitiesRepositoryProvider).getClubPosts(clubId);
});

// --- Can-post providers -------------------------------------------------------

final canPostClassProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(devModeProvider)) return true; // dev user is CR
  final profile = ref.watch(currentProfileProvider).value;
  if (profile == null) return false;
  return ref.watch(communitiesRepositoryProvider).canPostToGroup(
    GroupType.classGroup,
    scopeId: profile.classId,
  );
});

final canPostDeptProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(devModeProvider)) return true;
  return ref.watch(communitiesRepositoryProvider).canPostToGroup(GroupType.department);
});

final canPostTnpProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(devModeProvider)) return true;
  return ref.watch(communitiesRepositoryProvider).canPostToGroup(GroupType.tnp);
});

final canPostSportsProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(devModeProvider)) return true;
  return ref.watch(communitiesRepositoryProvider).canPostToGroup(GroupType.sports);
});

final canPostIntramuralProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(devModeProvider)) return true;
  return ref.watch(communitiesRepositoryProvider).canPostToGroup(GroupType.intramural);
});

final canPostClubProvider = FutureProvider.family<bool, String>((ref, clubId) async {
  if (ref.watch(devModeProvider)) return true;
  return ref.watch(communitiesRepositoryProvider).canPostToGroup(GroupType.club, scopeId: clubId);
});
