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
