import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'cr_repository.dart';

final crRepositoryProvider = Provider<CrRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return CrRepository(supabase);
});

/// Resolves the current CR's department + year + class scope.
final crCohortProvider = FutureProvider<CrCohortInfo>((ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  final rolesState = ref.watch(currentUserRolesProvider).asData?.value;
  final isDev = ref.watch(devModeProvider);
  final repo = ref.watch(crRepositoryProvider);
  return repo.resolveCrCohort(
    profile: profile,
    rolesState: rolesState,
    isDev: isDev,
  );
});

/// All students in the CR's department & same year, sorted naturally by roll number.
final crYearStudentsProvider =
    FutureProvider<List<CrStudentEntry>>((ref) async {
  final cohort = await ref.watch(crCohortProvider.future);
  if (!cohort.hasDeptAndYear) {
    return const [];
  }
  final isDev = ref.watch(devModeProvider);
  final repo = ref.watch(crRepositoryProvider);
  return repo.getDepartmentYearStudents(
    departmentId: cohort.departmentId!,
    year: cohort.year!,
    isDev: isDev,
  );
});

final canManageSectionsProvider = Provider<bool>((ref) =>
    !ref.watch(studentViewModeProvider) &&
    (ref.watch(effectiveUserRolesProvider).valueOrNull?.canReviewSections ??
        false));

class SectionInbox {
  const SectionInbox({this.missing = const [], this.requests = const []});
  final List<Map<String, dynamic>> missing;
  final List<Map<String, dynamic>> requests;
}

final crSectionInboxProvider =
    FutureProvider.autoDispose<SectionInbox>((ref) async {
  if (!ref.watch(canManageSectionsProvider) || ref.watch(devModeProvider)) {
    return const SectionInbox();
  }
  ref.watch(currentUserProvider);
  final data = await ref
      .watch(supabaseClientProvider)
      .rpc<Map<String, dynamic>>('cr_section_inbox');
  return SectionInbox(
    missing: List<Map<String, dynamic>>.from(data['missing'] as List),
    requests: List<Map<String, dynamic>>.from(data['requests'] as List),
  );
});
