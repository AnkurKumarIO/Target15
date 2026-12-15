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
        fullName: 'Aarav Sharma',
        rollNo: 'BT22CSE001',
        email: 'aarav@students.vnit.ac.in',
        year: 4,
        departmentCode: 'CSE',
        portfolio: 'General Secretary (Male)',
        photoUrl: devPhoto,
      ),
      const ScMemberAssignment(
        rowId: 'dev-sc-2',
        userId: 'dev-sc-2',
        fullName: 'Ananya Rao',
        rollNo: 'BT22ECE014',
        email: 'ananya@students.vnit.ac.in',
        year: 4,
        departmentCode: 'ECE',
        portfolio: 'General Secretary (Female)',
      ),
      const ScMemberAssignment(
        rowId: 'dev-sc-3',
        userId: 'dev-sc-3',
        fullName: 'Kabir Verma',
        rollNo: 'BT23MEC021',
        email: 'kabir@students.vnit.ac.in',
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
