import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../auth/data/dev_auth_provider.dart';
import '../../communities/data/communities_providers.dart';
import '../../communities/domain/group_post_model.dart';
import '../../roles/presentation/role_provider.dart';
import '../domain/mentor_models.dart';
import 'mentor_repository.dart';

// ── Dev fixtures & in-memory state ───────────────────────────────────────────

final devStudentMentorsProvider =
    StateProvider<List<StudentMentorAssignment>>((ref) => const [
          StudentMentorAssignment(
            rowId: 'dev-sm-1',
            userId: 'dev-user-001',
            fullName: 'VNIT Test Student',
            rollNo: 'BT21CSE001',
            email: 'testuser@students.vnit.ac.in',
            year: 3,
            departmentCode: 'CSE',
          ),
        ]);

final devMenteesProvider = StateProvider<List<MenteeAssignment>>((ref) => [
      MenteeAssignment(
        rowId: 'dev-mm-1',
        mentorId: 'dev-user-001',
        menteeId: 'dev-mentee-1',
        fullName: 'Aarav Sharma',
        rollNo: 'BT25CSE014',
        email: 'aarav.sharma@students.vnit.ac.in',
        year: 1,
        departmentCode: 'CSE',
        classLabel: 'CSE · Year 1 · Sec A',
        createdAt: DateTime(2026, 8, 1),
      ),
      MenteeAssignment(
        rowId: 'dev-mm-2',
        mentorId: 'dev-user-001',
        menteeId: 'dev-mentee-2',
        fullName: 'Priya Nair',
        rollNo: 'BT25CSE032',
        email: 'priya.nair@students.vnit.ac.in',
        year: 1,
        departmentCode: 'CSE',
        classLabel: 'CSE · Year 1 · Sec B',
        createdAt: DateTime(2026, 8, 2),
      ),
    ]);

const devMenteeCandidates = <MenteeCandidate>[
  MenteeCandidate(
    userId: 'dev-mentee-1',
    fullName: 'Aarav Sharma',
    rollNo: 'BT25CSE014',
    email: 'aarav.sharma@students.vnit.ac.in',
    year: 1,
    departmentCode: 'CSE',
    classLabel: 'CSE · Year 1 · Sec A',
  ),
  MenteeCandidate(
    userId: 'dev-mentee-2',
    fullName: 'Priya Nair',
    rollNo: 'BT25CSE032',
    email: 'priya.nair@students.vnit.ac.in',
    year: 1,
    departmentCode: 'CSE',
    classLabel: 'CSE · Year 1 · Sec B',
  ),
  MenteeCandidate(
    userId: 'dev-mentee-3',
    fullName: 'Rohan Deshmukh',
    rollNo: 'BT25ECE009',
    email: 'rohan.d@students.vnit.ac.in',
    year: 1,
    departmentCode: 'ECE',
    classLabel: 'ECE · Year 1 · Sec A',
  ),
  MenteeCandidate(
    userId: 'dev-mentee-4',
    fullName: 'Sneha Kulkarni',
    rollNo: 'BT25MEC041',
    email: 'sneha.k@students.vnit.ac.in',
    year: 1,
    departmentCode: 'MECH',
    classLabel: 'MECH · Year 1 · Sec A',
  ),
];

// ── Providers ────────────────────────────────────────────────────────────────

/// List of Student Mentors managed by the Student Council.
final studentMentorsProvider =
    FutureProvider<List<StudentMentorAssignment>>((ref) async {
  if (ref.watch(devModeProvider)) {
    return ref.watch(devStudentMentorsProvider);
  }
  return ref.watch(mentorRepositoryProvider).getStudentMentors();
});

/// True if the current user can post in the Student Mentor section.
/// Respects [studentViewModeProvider] so switching to normal student view
/// removes all mentor posting rights immediately.
final canPostMentorProvider = Provider<bool>((ref) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  if (rolesState == null) return false;
  return rolesState.isStudentMentor || rolesState.isAdmin;
});

/// Current mentor's manually selected mentees.
final myMenteesProvider = FutureProvider<List<MenteeAssignment>>((ref) async {
  final isDev = ref.watch(devModeProvider);
  final userId = ref.watch(currentUserProvider)?.id ??
      (isDev ? devUser.id : null);
  if (userId == null) return const [];

  if (isDev) {
    return ref
        .watch(devMenteesProvider)
        .where((m) => m.mentorId == userId)
        .toList();
  }
  return ref.watch(mentorRepositoryProvider).getMyMentees(userId);
});

/// Posts authored by the signed-in Student Mentor (shown in Mentor Dashboard -> Posts).
final mentorPostsProvider =
    StreamProvider.family<List<GroupPostModel>, String?>((ref, mentorId) {
  if (mentorId == null) return Stream.value(const []);
  if (ref.watch(devModeProvider)) {
    final added = ref.watch(devGroupPostsProvider);
    final deleted = ref.watch(deletedDevGroupIdsProvider);
    return Stream.value(
      added
          .where((p) =>
              !deleted.contains(p.id) &&
              p.groupType == GroupType.mentor &&
              p.authorId == mentorId)
          .toList(),
    );
  }
  return ref.watch(mentorRepositoryProvider).watchMentorPostsForAuthor(mentorId);
});

/// Mentors assigned to the current student (for the normal student My Mentor view).
final myAssignedMentorsProvider =
    FutureProvider<List<AssignedMentorInfo>>((ref) async {
  final isDev = ref.watch(devModeProvider);
  final userId = ref.watch(currentUserProvider)?.id ??
      (isDev ? devUser.id : null);
  if (userId == null) return const [];

  if (isDev) {
    return const [];
  }
  return ref.watch(mentorRepositoryProvider).getMyMentors(userId);
});

/// Mentor posts visible to the current student from their assigned mentor(s).
final menteeMentorPostsProvider = StreamProvider<List<GroupPostModel>>((ref) {
  final isDev = ref.watch(devModeProvider);
  final mentors = ref.watch(myAssignedMentorsProvider).valueOrNull;
  if (isDev) {
    if (mentors == null || mentors.isEmpty) return Stream.value(const []);
    final mentorIds = mentors.map((m) => m.mentorId).toSet();
    final added = ref.watch(devGroupPostsProvider);
    final deleted = ref.watch(deletedDevGroupIdsProvider);
    return Stream.value(
      added
          .where((p) =>
              !deleted.contains(p.id) &&
              p.groupType == GroupType.mentor &&
              mentorIds.contains(p.authorId))
          .toList(),
    );
  }
  if (mentors == null || mentors.isEmpty) {
    return Stream.value(const []);
  }
  final mentorIds = mentors.map((m) => m.mentorId).toSet();
  return ref.watch(mentorRepositoryProvider).watchMenteeMentorPosts().map(
        (posts) => posts.where((p) => mentorIds.contains(p.authorId)).toList(),
      );
});
