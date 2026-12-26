import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../auth/data/dev_auth_provider.dart';
import '../../communities/data/communities_providers.dart';
import '../../communities/domain/group_post_model.dart';
import '../../roles/presentation/role_provider.dart';
import '../../profile/presentation/profile_controller.dart';
import '../domain/mentor_models.dart';
import 'mentor_repository.dart';

// ── Dev fixtures & in-memory state ───────────────────────────────────────────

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

final studentMentorsProvider =
    FutureProvider.autoDispose<List<MentorName>>((ref) async {
  if (ref.watch(devModeProvider)) {
    return [(department: 'CSE', name: 'VNIT Test Student')];
  }
  ref.watch(currentUserProvider);
  return ref.watch(mentorRepositoryProvider).getStudentMentors();
});

/// True if the current user can post in the Student Mentor section.
/// Respects [studentViewModeProvider] so switching to normal student view
/// removes all mentor posting rights immediately.
final canPostMentorProvider = Provider<bool>((ref) {
  if (ref.watch(studentViewModeProvider)) return false;
  final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
  if (rolesState == null) return false;
  return rolesState.isStudentMentor;
});

/// Current mentor's assigned mentees.
final myMenteesProvider =
    FutureProvider.autoDispose<List<MenteeAssignment>>((ref) async {
  final isDev = ref.watch(devModeProvider);
  final userId =
      ref.watch(currentUserProvider)?.id ?? (isDev ? devUser.id : null);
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
  return ref
      .watch(mentorRepositoryProvider)
      .watchMentorPostsForAuthor(mentorId);
});

/// Mentors assigned to the current student (for the normal student My Mentor view).
final myAssignedMentorsProvider =
    FutureProvider.autoDispose<List<AssignedMentorInfo>>((ref) async {
  final isDev = ref.watch(devModeProvider);
  final userId =
      ref.watch(currentUserProvider)?.id ?? (isDev ? devUser.id : null);
  if (userId == null) return const [];

  if (isDev) {
    return const [];
  }
  return ref.watch(mentorRepositoryProvider).getMyMentors(userId);
});

/// Mentor posts visible to the current student from their assigned mentor(s).
final menteeMentorPostsProvider =
    StreamProvider.autoDispose<List<GroupPostModel>>((ref) {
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

/// Students need no assignment. A mentor reads the same year in Student View,
/// but the dashboard's posting permission remains disabled in that mode.
final commonMentorYearProvider = Provider<int?>((ref) {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null || !profile.isOnboarded) return null;
  final year = profile.year;
  if (year == 1 || year == 2) return year;
  if ((year == 3 || year == 4) &&
      ref.watch(rawUserRolesProvider).valueOrNull?.isStudentMentor == true) {
    return year! - 2;
  }
  return null;
});

final commonMentorPostsProvider =
    StreamProvider.autoDispose<List<GroupPostModel>>((ref) {
  final year = ref.watch(commonMentorYearProvider);
  if (year == null) return Stream.value(const []);
  if (ref.watch(devModeProvider)) {
    final removed = ref.watch(deletedDevGroupIdsProvider);
    return Stream.value(ref
        .watch(devGroupPostsProvider)
        .where((p) =>
            p.groupType == GroupType.mentorYear &&
            p.mentorYear == year &&
            p.isApproved &&
            !removed.contains(p.id))
        .toList());
  }
  ref.watch(currentUserProvider);
  return ref.watch(mentorRepositoryProvider).watchCommonPosts(year);
});
