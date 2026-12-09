import 'package:flutter_riverpod/flutter_riverpod.dart';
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

final scMembersProvider = FutureProvider<List<ScMemberAssignment>>((ref) {
  return ref.watch(councilRepositoryProvider).getScMembers();
});

final allDeptMembersProvider =
    FutureProvider.family<List<DeptCouncilAssignment>, String>(
  (ref, departmentId) =>
      ref.watch(councilRepositoryProvider).getAllDeptMembers(departmentId),
);
