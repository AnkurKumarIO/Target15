import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import '../data/adoption_repository.dart';
import '../domain/class_adoption_model.dart';

final selectedClassIdProvider = StateProvider<String?>((ref) {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  return profile?.classId;
});

final classAdoptionSummaryProvider = FutureProvider.family<ClassAdoptionSummary, String>((ref, classId) async {
  return ref.watch(adoptionRepositoryProvider).getClassSummary(classId);
});

final allClassesSummaryProvider = FutureProvider<List<ClassAdoptionSummary>>((ref) async {
  return ref.watch(adoptionRepositoryProvider).getAllClassSummaries();
});

final classRosterProvider = FutureProvider.family<List<StudentRosterItem>, String>((ref, classId) async {
  return ref.watch(adoptionRepositoryProvider).getClassStudents(classId);
});

