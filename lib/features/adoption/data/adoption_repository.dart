import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../domain/class_adoption_model.dart';
import '../../auth/data/dev_auth_provider.dart';

final adoptionRepositoryProvider = Provider<AdoptionRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AdoptionRepository(supabase, preview: ref.watch(devModeProvider));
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
    fullName: 'Student 16',
    rollNo: 'BT22CSE004',
    email: 'student16@example.com',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 14)),
  ),
  StudentRosterItem(
    id: 's-2',
    fullName: 'Student 17',
    rollNo: 'BT22CSE012',
    email: 'student17@example.com',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 12)),
  ),
  StudentRosterItem(
    id: 's-3',
    fullName: 'Student 18',
    rollNo: 'BT22CSE018',
    email: 'student18@example.com',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 8)),
  ),
  const StudentRosterItem(
    id: 's-4',
    fullName: 'Student 19',
    rollNo: 'BT22CSE025',
    email: 'student19@example.com',
    isOnboarded: false,
    createdAt: null,
  ),
  StudentRosterItem(
    id: 's-5',
    fullName: 'Student 20',
    rollNo: 'BT22CSE031',
    email: 'student20@example.com',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 5)),
  ),
  const StudentRosterItem(
    id: 's-6',
    fullName: 'Student 21',
    rollNo: 'BT22CSE049',
    email: 'student21@example.com',
    isOnboarded: false,
    createdAt: null,
  ),
  StudentRosterItem(
    id: 's-7',
    fullName: 'Student 22',
    rollNo: 'BT22CSE058',
    email: 'student22@example.com',
    isOnboarded: true,
    createdAt: DateTime.now().subtract(const Duration(days: 2)),
  ),
  const StudentRosterItem(
    id: 's-8',
    fullName: 'Student 23',
    rollNo: 'BT22CSE067',
    email: 'student23@example.com',
    isOnboarded: false,
    createdAt: null,
  ),
];

class AdoptionRepository {
  AdoptionRepository(this._supabase, {this.preview = false});
  final SupabaseClient _supabase;
  final bool preview;

  Future<ClassAdoptionSummary> getClassSummary(String classId) async {
    if (preview) {
      return _sampleClassSummaries.firstWhere((c) => c.classId == classId,
          orElse: () => _sampleClassSummaries.first);
    }
    final result = await _supabase.rpc<dynamic>('get_class_adoption_summary',
        params: {'p_class_id': classId});
    if (result is! Map<String, dynamic> ||
        result['class_id'] != classId ||
        result['total_registered'] is! num ||
        result['joined_this_week'] is! num ||
        result['joined_this_month'] is! num) {
      throw const FormatException('Invalid registration summary');
    }
    return ClassAdoptionSummary.fromJson(result);
  }

  Future<List<ClassAdoptionSummary>> getAllClassSummaries() async {
    if (preview) return _sampleClassSummaries;
    try {
      final result =
          await _supabase.rpc<dynamic>('get_all_class_adoption_summaries');
      if (result is List) {
        return result
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => ClassAdoptionSummary.fromJson(
                  Map<String, dynamic>.from(e),
                ))
            .toList();
      }
    } on PostgrestException catch (e) {
      // Fall back to direct aggregated queries if the batch RPC is not yet
      // deployed on Supabase (PGRST202 / undefined_function 42883).
      final isMissingRpc = e.code == 'PGRST202' ||
          e.code == '42883' ||
          e.message.contains('get_all_class_adoption_summaries');
      if (!isMissingRpc) rethrow;
    }

    return _getAllClassSummariesDirect();
  }

  /// Aggregates registration stats across all classes using paginated table
  /// queries rather than N+1 sequential per-class RPC round-trips.
  Future<List<ClassAdoptionSummary>> _getAllClassSummariesDirect() async {
    final classRows = await _supabase
        .from('classes')
        .select('id, year, section, departments(code)')
        .order('year')
        .order('section') as List<dynamic>;

    if (classRows.isEmpty) return [];

    final now = DateTime.now().toUtc();
    final weekAgo = now.subtract(const Duration(days: 7));
    final monthAgo = now.subtract(const Duration(days: 30));

    final totalByClass = <String, int>{};
    final weekByClass = <String, int>{};
    final monthByClass = <String, int>{};
    final latestByClass = <String, DateTime>{};

    const pageSize = 1000;
    var offset = 0;
    while (true) {
      final page = await _supabase
          .from('profiles')
          .select('class_id, created_at')
          .eq('is_onboarded', true)
          .not('class_id', 'is', null)
          .range(offset, offset + pageSize - 1) as List<dynamic>;

      for (final raw in page) {
        final row = raw as Map<String, dynamic>;
        final classId = row['class_id'] as String?;
        if (classId == null) continue;

        totalByClass[classId] = (totalByClass[classId] ?? 0) + 1;

        final createdStr = row['created_at'] as String?;
        final createdAt =
            createdStr != null ? DateTime.tryParse(createdStr)?.toUtc() : null;
        if (createdAt != null) {
          if (!createdAt.isBefore(weekAgo)) {
            weekByClass[classId] = (weekByClass[classId] ?? 0) + 1;
          }
          if (!createdAt.isBefore(monthAgo)) {
            monthByClass[classId] = (monthByClass[classId] ?? 0) + 1;
          }
          final prevLatest = latestByClass[classId];
          if (prevLatest == null || createdAt.isAfter(prevLatest)) {
            latestByClass[classId] = createdAt;
          }
        }
      }

      if (page.length < pageSize) break;
      offset += pageSize;
    }

    final summaries = classRows.map((raw) {
      final row = raw as Map<String, dynamic>;
      final classId = row['id'] as String;
      final dept = row['departments'] as Map<String, dynamic>?;
      final deptCode = (dept?['code'] as String?) ?? '';
      final year = (row['year'] as num?)?.toInt() ?? 1;
      final section = (row['section'] as String?) ?? 'A';
      final className = deptCode.isNotEmpty
          ? '$deptCode $year-$section'
          : 'Year $year - Sec $section';

      return ClassAdoptionSummary(
        classId: classId,
        className: className,
        departmentCode: deptCode,
        year: year,
        section: section,
        totalRegistered: totalByClass[classId] ?? 0,
        joinedThisWeek: weekByClass[classId] ?? 0,
        joinedThisMonth: monthByClass[classId] ?? 0,
        latestJoin: latestByClass[classId],
      );
    }).toList()
      ..sort((a, b) {
        final d = a.departmentCode.compareTo(b.departmentCode);
        if (d != 0) return d;
        final y = a.year.compareTo(b.year);
        if (y != 0) return y;
        return a.section.compareTo(b.section);
      });

    return summaries;
  }

  Future<List<StudentRosterItem>> getClassStudents(String classId) async {
    if (preview) return _sampleStudents;
    final rows = await _supabase
        .from('profiles')
        .select('id, full_name, roll_no, email, is_onboarded, created_at')
        .eq('class_id', classId)
        .order('roll_no', ascending: true);
    return rows.map(StudentRosterItem.fromJson).toList();
  }
}
