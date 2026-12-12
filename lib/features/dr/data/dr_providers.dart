import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'dr_repository.dart';

final drRepositoryProvider = Provider<DrRepository>((ref) {
  return DrRepository(ref.watch(supabaseClientProvider));
});

/// In-memory roster store when running in dev mode.
final devDrMembersProvider = StateProvider<List<DrMemberAssignment>>((ref) {
  return const [
    DrMemberAssignment(
      id: 'dev-m-cr-3a',
      departmentId: 'dept-cse',
      userId: 'dev-stu-1',
      post: 'cr',
      fullName: 'Aarav Sharma',
      rollNo: 'BT25CSE001',
      email: 'bt25cse001@students.vnit.ac.in',
      classId: 'cls-cse-3a',
      classYear: 3,
      classSection: 'A',
      profileYear: 3,
    ),
    DrMemberAssignment(
      id: 'dev-m-tnp-1',
      departmentId: 'dept-cse',
      userId: 'dev-stu-2',
      post: 'tnp_rep',
      fullName: 'Bhavna Deshmukh',
      rollNo: 'BT25CSE002',
      email: 'bt25cse002@students.vnit.ac.in',
      profileYear: 4,
    ),
    DrMemberAssignment(
      id: 'dev-m-sports-1',
      departmentId: 'dept-cse',
      userId: 'dev-stu-3',
      post: 'sports_secretary',
      fullName: 'Chetan Kulkarni',
      rollNo: 'BT25CSE003',
      email: 'bt25cse003@students.vnit.ac.in',
      profileYear: 3,
    ),
  ];
});

final drScopeProvider = FutureProvider<DrScopeInfo?>((ref) async {
  final profile = ref.watch(currentProfileProvider).value;
  final rolesState = ref.watch(effectiveUserRolesProvider).value;
  final isDev = ref.watch(devModeProvider);
  return ref.watch(drRepositoryProvider).resolveDrScope(
        profile: profile,
        rolesState: rolesState,
        isDev: isDev,
      );
});

final drRosterProvider = FutureProvider<DrRosterData>((ref) async {
  final scope = await ref.watch(drScopeProvider.future);
  if (scope == null) {
    return const DrRosterData(classes: [], members: []);
  }
  final isDev = ref.watch(devModeProvider);
  final repo = ref.watch(drRepositoryProvider);
  final classes = await repo.getDepartmentClasses(
    scope.departmentId,
    isDev: isDev,
  );
  final members = isDev
      ? ref
          .watch(devDrMembersProvider)
          .where((m) => m.departmentId == scope.departmentId)
          .toList()
      : await repo.getDeptRosterMembers(scope.departmentId);

  return DrRosterData(classes: classes, members: members);
});

/// Total and year-wise (1st–4th year) students in the DR's department,
/// sorted naturally by roll number.
final drDeptStudentsStatsProvider =
    FutureProvider<DrDeptStudentsStats>((ref) async {
  final scope = await ref.watch(drScopeProvider.future);
  if (scope == null) {
    return const DrDeptStudentsStats(totalCount: 0, byYear: {});
  }
  final isDev = ref.watch(devModeProvider);
  return ref.watch(drRepositoryProvider).getDepartmentStudentStatistics(
        scope.departmentId,
        isDev: isDev,
      );
});

final drActionsProvider = Provider<DrActions>((ref) => DrActions(ref));

class DrActions {
  DrActions(this._ref);

  final Ref _ref;

  Future<void> appointMember({
    required String departmentId,
    required ProfileModel profile,
    required String post,
    ClassModel? assignedClass,
    int? targetYear,
    String? replaceAssignmentId,
  }) async {
    final normalizedPost = canonicalDeptPostKey(post);
    final isLeadPost = normalizedPost == 'dr' || normalizedPost == 'adr';
    final isDev = _ref.read(devModeProvider);
    if (isDev) {
      _ref.read(devDrMembersProvider.notifier).update((list) {
        final next = list
            .where((m) => m.id != replaceAssignmentId)
            .where(
              (m) => !(m.departmentId == departmentId &&
                  m.userId == profile.id &&
                  canonicalDeptPostKey(m.post) == normalizedPost),
            )
            .toList();
        next.add(
          DrMemberAssignment(
            id: 'dev-m-${DateTime.now().microsecondsSinceEpoch}',
            departmentId: departmentId,
            userId: profile.id,
            post: post,
            fullName: profile.fullName ?? 'Student',
            rollNo: profile.rollNo ?? '—',
            email: profile.email,
            classId: assignedClass?.id,
            classYear: assignedClass?.year ?? targetYear,
            classSection: assignedClass?.section,
            profileYear: profile.year ?? targetYear,
            canPost: true,
            canManageMembers: isLeadPost,
          ),
        );
        return next;
      });
      _ref.invalidate(drRosterProvider);
      return;
    }

    // Determine permissions for the post being assigned:
    //   • DR / ADR   — can post to department feed & manage council members
    //   • CR / ACR   — can post to their class feed, cannot manage members
    //   • TNP Rep    — can post to the TNP channel, cannot manage members
    //   • Sports Sec — can post to the Sports channel, cannot manage members
    //   • Tech / Other dept council posts — canPost = true, cannot manage
    await _ref.read(drRepositoryProvider).assignMember(
          departmentId: departmentId,
          userId: profile.id,
          post: post,
          classId: assignedClass?.id,
          canPost: true,
          canManageMembers: isLeadPost,
          replaceAssignmentId: replaceAssignmentId,
        );
    _ref.invalidate(drRosterProvider);
    _ref.invalidate(currentUserRolesProvider);
  }

  Future<void> removeMember(String assignmentId) async {
    final isDev = _ref.read(devModeProvider);
    if (isDev) {
      _ref.read(devDrMembersProvider.notifier).update(
            (list) => list.where((m) => m.id != assignmentId).toList(),
          );
      _ref.invalidate(drRosterProvider);
      return;
    }

    await _ref.read(drRepositoryProvider).removeMember(assignmentId);
    _ref.invalidate(drRosterProvider);
    _ref.invalidate(currentUserRolesProvider);
  }
}
