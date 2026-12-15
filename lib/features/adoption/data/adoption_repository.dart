import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../domain/class_adoption_model.dart';

final adoptionRepositoryProvider = Provider<AdoptionRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AdoptionRepository(supabase);
});

const _sampleClassSummaries = [
  ClassAdoptionSummary(
    classId: 'cls-cse-3a',
    className: 'CSE 3-A',
    departmentCode: 'CSE',
    year: 3,
    section: 'A',
    totalRegistered: 52,
    joinedThisWeek: 4,
    joinedThisMonth: 18,
  ),
  ClassAdoptionSummary(
    classId: 'cls-cse-3b',
    className: 'CSE 3-B',
    departmentCode: 'CSE',
    year: 3,
    section: 'B',
    totalRegistered: 44,
    joinedThisWeek: 2,
    joinedThisMonth: 11,
  ),
  ClassAdoptionSummary(
    classId: 'cls-ece-2a',
    className: 'ECE 2-A',
    departmentCode: 'ECE',
    year: 2,
    section: 'A',
    totalRegistered: 39,
    joinedThisWeek: 7,
    joinedThisMonth: 22,
  ),
  ClassAdoptionSummary(
    classId: 'cls-mech-4a',
    className: 'MECH 4-A',
    departmentCode: 'MECH',
    year: 4,
    section: 'A',
    totalRegistered: 61,
    joinedThisWeek: 1,
    joinedThisMonth: 5,
  ),
];

final _sampleStudents = [
  StudentRosterItem(
    id: 's-1',
    fullName: 'Aarav Patel',
    rollNo: 'BT22CSE004',
    email: 'aarav.patel@students.vnit.ac.in',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 14)),
  ),
  StudentRosterItem(
    id: 's-2',
    fullName: 'Ananya Deshmukh',
    rollNo: 'BT22CSE012',
    email: 'ananya.d@students.vnit.ac.in',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 12)),
  ),
  StudentRosterItem(
    id: 's-3',
    fullName: 'Devansh Kulkarni',
    rollNo: 'BT22CSE018',
    email: 'devansh.k@students.vnit.ac.in',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 8)),
  ),
  const StudentRosterItem(
    id: 's-4',
    fullName: 'Ishaan Verma',
    rollNo: 'BT22CSE025',
    email: 'ishaan.v@students.vnit.ac.in',
    isOnboarded: false,
    createdAt: null,
  ),
  StudentRosterItem(
    id: 's-5',
    fullName: 'Meera Nambiar',
    rollNo: 'BT22CSE031',
    email: 'meera.n@students.vnit.ac.in',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 5)),
  ),
  const StudentRosterItem(
    id: 's-6',
    fullName: 'Rohan Shinde',
    rollNo: 'BT22CSE049',
    email: 'rohan.s@students.vnit.ac.in',
    isOnboarded: false,
    createdAt: null,
  ),
  StudentRosterItem(
    id: 's-7',
    fullName: 'Tanvi Joshi',
    rollNo: 'BT22CSE058',
    email: 'tanvi.j@students.vnit.ac.in',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 2)),
  ),
  const StudentRosterItem(
    id: 's-8',
    fullName: 'Yashwardhan Rao',
    rollNo: 'BT22CSE067',
    email: 'yash.rao@students.vnit.ac.in',
    isOnboarded: false,
    createdAt: null,
  ),
];

class AdoptionRepository {
  AdoptionRepository(this._supabase);
  final SupabaseClient _supabase;

  Future<ClassAdoptionSummary> getClassSummary(String classId) async {
    try {
      final res = await _supabase.rpc<dynamic>(
        'get_class_adoption_summary',
        params: {'p_class_id': classId},
      );
      if (res is Map<String, dynamic>) {
        return ClassAdoptionSummary.fromJson(res);
      }
    } catch (_) {}

    return _sampleClassSummaries.firstWhere(
      (c) => c.classId == classId,
      orElse: () => _sampleClassSummaries.first,
    );
  }

  Future<List<ClassAdoptionSummary>> getAllClassSummaries() async {
    try {
      final res = await _supabase.from('classes').select('id, year, section, departments(code)');
      if (res.isNotEmpty) {
        final list = <ClassAdoptionSummary>[];
        for (final row in res) {
          final cid = row['id'] as String;
          final dept = (row['departments'] as Map<String, dynamic>?)?['code']?.toString() ?? '';
          final yr = row['year'] as int? ?? 1;
          final sec = row['section'] as String? ?? 'A';

          final summaryRes = await _supabase.rpc<dynamic>(
            'get_class_adoption_summary',
            params: {'p_class_id': cid},
          );

          if (summaryRes is Map<String, dynamic>) {
            list.add(ClassAdoptionSummary.fromJson(summaryRes));
          } else {
            list.add(ClassAdoptionSummary(
              classId: cid,
              className: '$dept $yr-$sec',
              departmentCode: dept,
              year: yr,
              section: sec,
              totalRegistered: 0,
              joinedThisWeek: 0,
              joinedThisMonth: 0,
            ));
          }
        }
        return list;
      }
    } catch (_) {}

    return _sampleClassSummaries;
  }

  Future<List<StudentRosterItem>> getClassStudents(String classId) async {
    try {
      final res = await _supabase
          .from('profiles')
          .select('id, full_name, roll_no, email, is_onboarded, created_at')
          .eq('class_id', classId)
          .order('roll_no', ascending: true);

      return (res as List<dynamic>)
          .map((item) => StudentRosterItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return _sampleStudents;
    }
  }
}
