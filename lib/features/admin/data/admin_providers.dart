import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'admin_repository.dart';
import '../../profile/domain/department_model.dart';
import '../../profile/domain/class_model.dart';

final adminStatsProvider = FutureProvider<AdminStats>((ref) {
  return ref.watch(adminRepositoryProvider).getStats();
});

final adminUsersProvider = FutureProvider<List<AdminUserRecord>>((ref) {
  return ref.watch(adminRepositoryProvider).getAdminUsers();
});

final adminElevatedUsersProvider = FutureProvider<List<AdminUserRecord>>((ref) {
  return ref.watch(adminRepositoryProvider).getElevatedUsers();
});

/// Key for querying users in a specific department and optional academic year.
class BranchYearQuery {
  const BranchYearQuery({required this.departmentId, this.year});

  final String departmentId;
  final int? year;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BranchYearQuery &&
          runtimeType == other.runtimeType &&
          departmentId == other.departmentId &&
          year == other.year;

  @override
  int get hashCode => Object.hash(departmentId, year);
}

final adminBranchYearUsersProvider =
    FutureProvider.family<List<AdminUserRecord>, BranchYearQuery>((ref, query) {
  return ref.watch(adminRepositoryProvider).getUsersByBranchAndYear(
        departmentId: query.departmentId,
        year: query.year,
      );
});

final adminDepartmentsProvider = FutureProvider<List<DepartmentModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getDepartments();
});

final adminClassesProvider =
    FutureProvider.family<List<ClassModel>, String>((ref, departmentId) {
  return ref.watch(adminRepositoryProvider).getClassesForDept(departmentId);
});

final adminReleasesProvider = FutureProvider<List<AppReleaseSummary>>((ref) {
  return ref.watch(adminRepositoryProvider).getReleases();
});
