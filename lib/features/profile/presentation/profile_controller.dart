import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../auth/data/dev_auth_provider.dart';
import '../data/profile_repository.dart';
import '../domain/class_model.dart';
import '../domain/department_model.dart';
import '../domain/profile_model.dart';

/// Provider for departments list
final departmentsListProvider =
    FutureProvider<List<DepartmentModel>>((ref) async {
  if (ref.watch(devModeProvider)) {
    return devDepartments;
  }
  final repo = ref.watch(profileRepositoryProvider);
  return repo.getDepartments();
});

/// Parameter for fetching classes
class ClassesQueryParam {
  const ClassesQueryParam({required this.departmentId, required this.year});
  final String departmentId;
  final int year;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClassesQueryParam &&
          runtimeType == other.runtimeType &&
          departmentId == other.departmentId &&
          year == other.year;

  @override
  int get hashCode => departmentId.hashCode ^ year.hashCode;
}

/// Provider for classes filtered by department and year
final classesListProvider =
    FutureProvider.family<List<ClassModel>, ClassesQueryParam>(
  (ref, param) async {
    ref.watch(currentProfileProvider.select((p) => p.valueOrNull?.id));
    if (ref.watch(devModeProvider)) {
      return devClasses
          .where((c) =>
              c.departmentId == param.departmentId && c.year == param.year)
          .toList();
    }
    final repo = ref.watch(profileRepositoryProvider);
    return repo.getClassesByDepartmentAndYear(
      departmentId: param.departmentId,
      year: param.year,
    );
  },
);

extension SectionProfile on ProfileModel {
  ClassesQueryParam? get cohort => departmentId == null || year == null
      ? null
      : ClassesQueryParam(departmentId: departmentId!, year: year!);

  bool get hasValidSection =>
      classId != null &&
      classModel?.id == classId &&
      classModel?.departmentId == departmentId &&
      classModel?.year == year;
}

/// Never interpret a failed lookup as an unconfigured cohort.
final sectionRequiredProvider = Provider<bool>((ref) {
  final cohort = ref.watch(currentProfileProvider.select((state) {
    final profile = state.valueOrNull;
    return profile != null && profile.isOnboarded && !profile.hasValidSection
        ? profile.cohort
        : null;
  }));
  if (cohort == null) return false;
  final source = classesListProvider(cohort);
  final options = ref.watch(source);
  if (options.asData?.value.isEmpty == true) {
    final listener =
        AppLifecycleListener(onResume: () => ref.invalidate(source));
    ref.onDispose(listener.dispose);
    return false;
  }
  return true;
});

/// State notifier for current user profile
final currentProfileProvider =
    StateNotifierProvider<CurrentProfileNotifier, AsyncValue<ProfileModel?>>(
        (ref) {
  final repo = ref.watch(profileRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final isDev = ref.watch(devModeProvider);
  return CurrentProfileNotifier(
    repo,
    user?.id,
    userEmail: user?.email,
    isDev: isDev,
  );
});

class CurrentProfileNotifier extends StateNotifier<AsyncValue<ProfileModel?>> {
  CurrentProfileNotifier(
    this._repository,
    this._userId, {
    String? userEmail,
    this.isDev = false,
  })  : _userEmail = userEmail,
        super(const AsyncValue.loading()) {
    loadProfile();
  }

  final ProfileRepository _repository;
  final String? _userId;
  final String? _userEmail;
  final bool isDev;

  Future<void> loadProfile() async {
    if (isDev) {
      state = AsyncValue.data(devProfile);
      return;
    }

    if (_userId == null) {
      state = const AsyncValue.data(null);
      return;
    }

    state = const AsyncValue.loading();
    try {
      var profile = await _repository.getProfile(_userId);
      if (!mounted) return;
      if (profile == null && _userEmail != null && _userEmail.isNotEmpty) {
        profile = await _repository.ensureProfile(
          userId: _userId,
          email: _userEmail,
        );
        if (!mounted) return;
      }
      state = AsyncValue.data(profile);
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> completeSection(ClassModel selected) async {
    final profile = state.requireValue!;
    if (!profile.isOnboarded ||
        profile.hasValidSection ||
        selected.departmentId != profile.departmentId ||
        selected.year != profile.year) {
      throw StateError('Section is not eligible');
    }
    if (!isDev) await _repository.chooseSection(selected.id, initial: true);
    if (mounted) {
      state = AsyncData(
          profile.copyWith(classId: selected.id, classModel: selected));
    }
  }

  Future<bool> updateProfile({
    required String fullName,
    required String rollNo,
    required String departmentId,
    required int year,
    String? classId,
    DepartmentModel? department,
    ClassModel? classModel,
  }) async {
    if (state.hasError) return false;
    final current = state.valueOrNull;
    if (current != null && current.isOnboarded) {
      return false;
    }

    final baseProfile = current ??
        (_userId != null
            ? ProfileModel(id: _userId, email: _userEmail ?? '')
            : null);
    if (baseProfile == null) return false;

    if (isDev) {
      final resolvedDepartment = department ??
          devDepartments.where((d) => d.id == departmentId).firstOrNull;
      final resolvedClass = classModel ??
          (classId != null
              ? devClasses.where((c) => c.id == classId).firstOrNull
              : null);
      final updated = ProfileModel(
        id: baseProfile.id,
        email: baseProfile.email,
        fullName: fullName,
        rollNo: rollNo,
        departmentId: departmentId,
        year: year,
        classId: classId,
        isOnboarded: true,
        department: resolvedDepartment,
        classModel: resolvedClass,
        createdAt: baseProfile.createdAt,
      );
      if (!mounted) return false;
      state = AsyncValue.data(updated);
      return true;
    }

    try {
      final updated = await _repository.updateProfile(
        ProfileModel(
          id: baseProfile.id,
          email: baseProfile.email,
          fullName: fullName,
          rollNo: rollNo,
          departmentId: departmentId,
          year: year,
          classId: classId,
          isOnboarded: true,
          department: department ?? baseProfile.department,
          classModel: classModel,
          createdAt: baseProfile.createdAt,
        ),
      );
      if (!mounted) return false;
      state = AsyncValue.data(updated);
      return true;
    } catch (_) {
      return false;
    }
  }
}
