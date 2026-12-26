import 'package:college_buddy/features/posts/feed_terms.dart';
import '../../../core/services/retry_read.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../domain/campus_post_model.dart';
import '../domain/post_change_model.dart';
import 'campus_feed_repository.dart';

// --- Feed Filter State --------------------------------------------------------

class FeedFilter {
  const FeedFilter({
    this.clubId,
    this.kind,
    this.date,
  });

  final String? clubId;
  final PostKind? kind;
  final DateTime? date;

  FeedFilter copyWith({
    String? Function()? clubId,
    PostKind? Function()? kind,
    DateTime? Function()? date,
  }) {
    return FeedFilter(
      clubId: clubId != null ? clubId() : this.clubId,
      kind: kind != null ? kind() : this.kind,
      date: date != null ? date() : this.date,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FeedFilter &&
          runtimeType == other.runtimeType &&
          clubId == other.clubId &&
          kind == other.kind &&
          date == other.date;

  @override
  int get hashCode => Object.hash(clubId, kind, date);
}

final campusSearchProvider = StateProvider<String>((ref) {
  ref.watch(currentUserProvider.select((user) => user?.id));
  return '';
});
final dashboardSearchProvider = StateProvider.autoDispose<String>((ref) {
  ref.watch(currentUserProvider.select((user) => user?.id));
  return '';
});

final campusFeedFilterProvider = StateProvider<FeedFilter>((ref) {
  return const FeedFilter();
});

// --- Dev Fixtures -------------------------------------------------------------

DateTime _daysFromNow(int days, {int hours = 0}) =>
    DateTime.now().add(Duration(days: days, hours: hours));

DateTime _daysAgo(int days, {int hours = 0}) =>
    DateTime.now().subtract(Duration(days: days, hours: hours));

final devCampusPostOverridesProvider =
    StateProvider<List<CampusPostModel>>((ref) => const []);

final List<CampusPostModel> _devCampusPosts = [
  CampusPostModel(
    id: 'post-1',
    authorId: 'dev-user-001',
    authorName: 'Student 01',
    authorRole: 'Club Head',
    clubId: 'club-acm',
    clubName: 'Club A',
    kind: PostKind.event,
    title: '24-Hour Hackathon',
    body:
        'Join the biggest annual hackathon on campus! Work in teams of 3–4, build groundbreaking solutions for smart campus problems, and win prizes worth ₹50,000. Food and refreshments provided.',
    venue: 'Computer Science Department, Lab 201 & LT-1',
    startsAt: _daysFromNow(3, hours: 9),
    endsAt: _daysFromNow(4, hours: 9),
    posterUrl: null,
    links: const [
      PostLink(url: 'https://example.com/hackathon', label: 'Hackathon Portal'),
    ],
    status: PostStatus.approved,
    createdAt: _daysAgo(2),
    version: 2,
    rsvpCount: 42,
    isRsvped: true,
  ),
  CampusPostModel(
    id: 'post-2',
    authorId: 'council-head-001',
    authorName: 'VNIT Test Student',
    authorRole: 'Council Member',
    clubId: null,
    clubName: null,
    kind: PostKind.recruitment,
    title: 'Aarohi Cultural Fest: Core Committee Recruitment',
    body:
        'Applications are now open for Aarohi 2027 Core Committee positions: Sponsorship, Public Relations, Logistics, and Creative Design. Open to 2nd and 3rd year students across all branches.',
    venue: 'Auditorium Foyer / Online Form',
    startsAt: _daysFromNow(1, hours: 17),
    endsAt: _daysFromNow(7, hours: 23),
    posterUrl: null,
    status: PostStatus.approved,
    createdAt: _daysAgo(1),
    version: 1,
    rsvpCount: 18,
    isRsvped: false,
  ),
  CampusPostModel(
    id: 'post-3',
    authorId: 'council-head-001',
    authorName: 'Dean Student Welfare',
    clubId: null,
    clubName: null,
    kind: PostKind.notice,
    title: 'Hostel Gate Timings & ID Card Verification Notice',
    body:
        'All resident students are requested to carry their physical ID cards after 9:30 PM. Gate entries must be recorded at security kiosks.',
    venue: 'Main Gate & Hostel Checkpoints',
    startsAt: _daysFromNow(0),
    endsAt: null,
    posterUrl: null,
    status: PostStatus.approved,
    createdAt: _daysAgo(3),
    version: 1,
    rsvpCount: 0,
    isRsvped: false,
  ),
  CampusPostModel(
    id: 'post-4',
    authorId: 'dev-user-001',
    authorName: 'Student 01',
    authorRole: 'Club Head',
    clubId: 'club-music',
    clubName: 'Club D',
    kind: PostKind.event,
    title: 'Acoustic Jam Night Under the Stars',
    body:
        'Unplugged indie, rock, and classical acoustic performances. Open mic slots available for solo performers and duets. Bring your instruments!',
    venue: 'Amphitheatre (Near OAT)',
    startsAt: _daysFromNow(5, hours: 19),
    endsAt: _daysFromNow(5, hours: 22),
    posterUrl: null,
    status: PostStatus.pending,
    createdAt: _daysAgo(0, hours: 3),
    version: 1,
    rsvpCount: 5,
    isRsvped: false,
  ),
  CampusPostModel(
    id: 'post-5',
    authorId: 'dev-user-001',
    authorName: 'Student 01',
    authorRole: 'Club Head',
    clubId: 'club-lit',
    clubName: 'Club C',
    kind: PostKind.notice,
    title: 'Parliamentary Debate Orientation',
    body: 'Draft notice for debating championship orientation.',
    venue: 'Room 102',
    startsAt: _daysFromNow(2),
    endsAt: null,
    posterUrl: null,
    status: PostStatus.rejected,
    rejectionReason:
        'Please specify the exact timing and faculty advisor approval.',
    createdAt: _daysAgo(4),
    version: 1,
    rsvpCount: 0,
    isRsvped: false,
  ),
];

final List<PostChangeModel> _devPostChanges = [
  PostChangeModel(
    id: 'ch-1',
    postId: 'post-1',
    field: 'venue',
    oldValue: 'Seminar Hall 3',
    newValue: 'Computer Science Department, Lab 201 & LT-1',
    changedBy: 'dev-user-001',
    changedByName: 'Student 01',
    changedAt: _daysAgo(1, hours: 4),
  ),
];

// --- Feed Providers -----------------------------------------------------------

/// True if the current user can see the campus feed approvals panel.
final isCouncilMemberProvider = Provider<bool>((ref) {
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  return rolesState?.isCouncilMember ?? false;
});

final campusPostAudienceTargetsProvider =
    FutureProvider<List<CampusPostAudienceTarget>>((ref) async {
  if (ref.watch(devModeProvider)) {
    return const [
      CampusPostAudienceTarget(
        userId: 'dev-dr-cse',
        displayName: 'Demo DR · CSE (DR)',
      ),
      CampusPostAudienceTarget(
        userId: 'dev-adr-ece',
        displayName: 'Demo ADR · ECE (ADR)',
      ),
    ];
  }
  return ref.watch(campusFeedRepositoryProvider).getDrAudienceTargets();
});

/// True if the current user is a trusted poster on the campus feed
/// (SC only — posts auto-approved, can access approvals panel).
/// DR/ADR are NOT trusted campus posters; they govern their own dept channels.
final isTrustedCampusPosterProvider = Provider<bool>((ref) {
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  return rolesState?.isTrustedCampusPoster ?? false;
});

/// True if the current user holds an elevated club role (`head` or `can_post`)
/// in `club_members`, which may exist without a `user_roles` row.
final hasClubPostingRoleProvider = StreamProvider<bool>((ref) {
  if (ref.watch(devModeProvider)) {
    return Stream.value(ref.watch(devRoleProvider) == DevPreviewRole.clubHead);
  }
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(false);

  final supabase = ref.watch(supabaseClientProvider);
  return supabase
      .from('club_members')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map(
        (rows) => rows.any(
          (r) => r['can_post'] == true || r['role'] == 'head',
        ),
      );
});

/// True if the current user holds an eligible leadership/rep role and may
/// submit campus notices/events; hidden for plain students, CRs/ACRs (who post
/// class notices inside CR Dashboard), and general department council posts
/// (who post under Department Notices).
final canCreateCampusPostProvider = Provider<bool>((ref) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  if (rolesState == null) return false;
  final hasElevatedRole = rolesState.roles.any(
        (r) => r.role != AppRole.student && r.role != AppRole.classRep,
      ) ||
      rolesState.deptCouncilRoles.any(
        (r) => r.isLead || r.isTnpRep || r.isSportsSec,
      );
  if (hasElevatedRole) return true;
  return ref.watch(hasClubPostingRoleProvider).asData?.value ?? false;
});

final deletedDevCampusIdsProvider = StateProvider<Set<String>>((_) => {});

List<CampusPostModel> _mergedDevPosts(Ref ref) {
  final deleted = ref.watch(deletedDevCampusIdsProvider);
  final overrides = ref.watch(devCampusPostOverridesProvider);
  final overrideIds = overrides.map((p) => p.id).toSet();
  return [
    ...overrides,
    ..._devCampusPosts.where((p) => !overrideIds.contains(p.id)),
  ].where((p) => !deleted.contains(p.id)).toList();
}

final _feedChanges = StreamProvider.autoDispose<int>(
    (ref) => ref.watch(campusFeedRepositoryProvider).changes());

Future<List<CampusPostModel>> Function(CampusPostModel?) pageLoader(Ref ref,
    {bool dashboard = false, bool upcoming = false, String search = ''}) {
  final repo = ref.watch(campusFeedRepositoryProvider);
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  final uid = ref.watch(currentUserProvider)?.id;
  final filter = dashboard || upcoming
      ? const FeedFilter()
      : ref.watch(campusFeedFilterProvider);
  ref.watch(_feedChanges);
  return (after) => retryRead(() => repo
      .getApprovedPosts(
          after: after,
          search: search,
          currentUserId: uid,
          clubId: filter.clubId,
          kind: upcoming ? PostKind.event : filter.kind,
          date: filter.date,
          studentYear: profile?.year ?? profile?.classModel?.year,
          dashboard: dashboard,
          upcoming: upcoming)
      .timeout(const Duration(seconds: 12)));
}

final upcomingCampusEventsProvider =
    FutureProvider.autoDispose<List<CampusPostModel>>((ref) async {
  if (ref.watch(devModeProvider)) return [];
  return pageLoader(ref, upcoming: true)(null);
});

// Dashboard moderation must not inherit a student's Home filters.
Stream<List<CampusPostModel>> _approvedPosts(Ref ref) {
  if (ref.watch(devModeProvider)) {
    return Stream.value(_mergedDevPosts(ref)
        .where((p) => p.status == PostStatus.approved)
        .toList());
  }
  return pageLoader(ref, dashboard: true)(null).asStream();
}

final dashboardFeedProvider =
    StreamProvider.autoDispose<List<CampusPostModel>>((ref) {
  final search = ref.watch(dashboardSearchProvider);
  if (search.isEmpty) return _approvedPosts(ref);
  if (ref.watch(devModeProvider)) {
    final terms = FeedTerms(search);
    return _approvedPosts(ref)
        .map((posts) => posts.where(terms.campus).toList());
  }
  return pageLoader(ref, dashboard: true, search: search)(null).asStream();
});

bool isCampusPostVisibleInStudentFeed(CampusPostModel post, int? viewerYear) {
  switch (post.audience) {
    case CampusPostAudience.everyone:
      return true;
    case CampusPostAudience.firstYear:
      return viewerYear == 1;
    case CampusPostAudience.secondYear:
      return viewerYear == 2;
    case CampusPostAudience.thirdYear:
      return viewerYear == 3;
    case CampusPostAudience.departmentCouncil:
    case CampusPostAudience.specificDr:
      return false;
  }
}

final campusFeedProvider = StreamProvider<List<CampusPostModel>>((ref) {
  final search = ref.watch(campusSearchProvider);
  if (!ref.watch(devModeProvider)) {
    if (ref.watch(currentUserProvider) == null) return Stream.value([]);
    return pageLoader(ref, search: search)(null).asStream();
  }
  final filter = ref.watch(campusFeedFilterProvider);
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  final viewerYear = profile?.year ?? profile?.classModel?.year;
  return _approvedPosts(ref).map((posts) {
    posts = posts
        .where((post) => isCampusPostVisibleInStudentFeed(post, viewerYear))
        .toList();
    if (search.isNotEmpty) {
      posts = posts.where(FeedTerms(search).campus).toList();
    }
    if (filter.clubId != null && filter.clubId!.isNotEmpty) {
      posts = posts.where((p) => p.clubId == filter.clubId).toList();
    }
    if (filter.kind != null) {
      posts = posts.where((p) => p.kind == filter.kind).toList();
    }
    if (filter.date != null) {
      posts = posts.where((p) {
        if (p.startsAt == null) return false;
        return p.startsAt!.year == filter.date!.year &&
            p.startsAt!.month == filter.date!.month &&
            p.startsAt!.day == filter.date!.day;
      }).toList();
    }
    return posts;
  });
});

final drCouncilMessagesProvider = StreamProvider<List<CampusPostModel>>((ref) {
  final roles = ref.watch(rawUserRolesProvider).asData?.value;
  if (ref.watch(studentViewModeProvider) ||
      !(roles?.isDeptCouncilLead ?? false)) {
    return Stream.value(const []);
  }
  final userId = ref.watch(currentUserProvider)?.id ??
      (ref.watch(devModeProvider) ? devUser.id : null);

  return _approvedPosts(ref).map((posts) => posts.where((post) {
        if (post.audience == CampusPostAudience.departmentCouncil) {
          return true;
        }
        return post.audience == CampusPostAudience.specificDr &&
            userId != null &&
            post.audienceTargetIds.contains(userId);
      }).toList());
});

final myPostsProvider = FutureProvider<List<CampusPostModel>>((ref) async {
  final isDev = ref.watch(devModeProvider);
  if (isDev) {
    return _mergedDevPosts(ref)
        .where((p) => p.authorId == 'dev-user-001')
        .toList();
  }

  final repo = ref.watch(campusFeedRepositoryProvider);
  final currentUserId = ref.watch(currentUserProvider)?.id ?? '';
  return repo.getMyPosts(currentUserId);
});

final pendingApprovalsProvider = StreamProvider<List<CampusPostModel>>((ref) {
  final isDev = ref.watch(devModeProvider);
  if (isDev) {
    return Stream.value(_mergedDevPosts(ref)
        .where((p) => p.status == PostStatus.pending)
        .toList());
  }
  return ref.watch(campusFeedRepositoryProvider).watchPendingApprovals();
});

final postDetailProvider =
    FutureProvider.family<CampusPostModel, String>((ref, postId) async {
  final isDev = ref.watch(devModeProvider);
  if (isDev) {
    return _mergedDevPosts(ref).firstWhere((p) => p.id == postId);
  }

  final repo = ref.watch(campusFeedRepositoryProvider);
  final currentUserId = ref.watch(currentUserProvider)?.id;
  return repo.getPostDetails(postId, currentUserId: currentUserId);
});

final postChangesProvider =
    FutureProvider.family<List<PostChangeModel>, String>((ref, postId) async {
  final isDev = ref.watch(devModeProvider);
  if (isDev) {
    return _devPostChanges.where((c) => c.postId == postId).toList();
  }

  final repo = ref.watch(campusFeedRepositoryProvider);
  return repo.getPostChanges(postId);
});
