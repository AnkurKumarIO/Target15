import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/data/dev_auth_provider.dart';
import '../../roles/presentation/role_provider.dart';
import 'council_repository.dart';

final overviewStatsProvider = FutureProvider<Map<String, int>>((ref) {
  return ref.watch(councilRepositoryProvider).getOverviewStats();
});

final councilDepartmentsProvider = FutureProvider((ref) {
  return ref.watch(councilRepositoryProvider).getDepartments();
});

final deptLeadsProvider = FutureProvider.family<List<DeptCouncilAssignment>, String>(
  (ref, departmentId) => ref.watch(councilRepositoryProvider).getDeptLeads(departmentId),
);

final clubsWithHeadsProvider = FutureProvider<List<ClubHeadAssignment>>((ref) {
  return ref.watch(councilRepositoryProvider).getClubsWithHeads();
});

final scMembersProvider = FutureProvider<List<ScMemberAssignment>>((ref) async {
  if (ref.watch(devModeProvider)) {
    final devPhoto = ref.watch(devScPhotoUrlProvider);
    return [
      ScMemberAssignment(
        rowId: 'dev-sc-1',
        userId: 'dev-user-001',
        fullName: 'Student 05',
        rollNo: 'BT22CSE001',
        email: 'student05@example.com',
        year: 4,
        departmentCode: 'CSE',
        portfolio: 'General Secretary (Male)',
        photoUrl: devPhoto,
      ),
      const ScMemberAssignment(
        rowId: 'dev-sc-2',
        userId: 'dev-sc-2',
        fullName: 'Student 29',
        rollNo: 'BT22ECE014',
        email: 'student29@example.com',
        year: 4,
        departmentCode: 'ECE',
        portfolio: 'General Secretary (Female)',
      ),
      const ScMemberAssignment(
        rowId: 'dev-sc-3',
        userId: 'dev-sc-3',
        fullName: 'Student 30',
        rollNo: 'BT23MEC021',
        email: 'student30@example.com',
        year: 3,
        departmentCode: 'MEC',
        portfolio: 'Cultural Secretary',
      ),
    ];
  }
  return ref.watch(councilRepositoryProvider).getScMembers();
});

final allDeptMembersProvider =
    FutureProvider.family<List<DeptCouncilAssignment>, String>(
  (ref, departmentId) =>
      ref.watch(councilRepositoryProvider).getAllDeptMembers(departmentId),
);
