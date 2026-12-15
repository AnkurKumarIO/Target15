import 'package:college_buddy/features/council/data/council_repository.dart';
import 'package:college_buddy/features/council/presentation/screens/council_departments_tab.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCouncilRepository implements CouncilRepository {
  _FakeCouncilRepository({
    List<DeptCouncilAssignment>? initialLeads,
  }) : leads = List<DeptCouncilAssignment>.from(initialLeads ?? const []);

  final List<DeptCouncilAssignment> leads;
  final List<String> removedIds = [];

  static const _dept = DepartmentModel(
    id: 'dept-cse',
    name: 'Computer Science and Engineering',
    code: 'CSE',
  );

  static const _students = [
    ProfileModel(
      id: 'user-a',
      email: 'a@students.vnit.ac.in',
      fullName: 'Aarav Sharma',
      rollNo: 'BT23CSE001',
    ),
    ProfileModel(
      id: 'user-b',
      email: 'b@students.vnit.ac.in',
      fullName: 'Ananya Rao',
      rollNo: 'BT23CSE002',
    ),
    ProfileModel(
      id: 'user-c',
      email: 'c@students.vnit.ac.in',
      fullName: 'Kabir Verma',
      rollNo: 'BT23CSE003',
    ),
    ProfileModel(
      id: 'user-d',
      email: 'd@students.vnit.ac.in',
      fullName: 'Meera Joshi',
      rollNo: 'BT23CSE004',
    ),
  ];

  @override
  Future<List<DepartmentModel>> getDepartments() async => const [_dept];

  @override
  Future<List<DeptCouncilAssignment>> getDeptLeads(String departmentId) async {
    return List<DeptCouncilAssignment>.from(leads);
  }

  @override
  Future<List<DeptCouncilAssignment>> getAllDeptMembers(
    String departmentId,
  ) async {
    return List<DeptCouncilAssignment>.from(leads);
  }

  @override
  Future<Map<String, int>> getOverviewStats() async => const {
        'totalStudents': 100,
        'pendingApprovals': 0,
        'deptsMissingDr': 0,
        'clubsMissingHead': 0,
      };

  @override
  Future<List<ProfileModel>> searchUsers(String query) async {
    final q = query.trim().toLowerCase();
    return _students
        .where((s) =>
            (s.fullName ?? '').toLowerCase().contains(q) ||
            (s.rollNo ?? '').toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<List<String>> getUserExistingPosts(String userId) async => const [];

  @override
  Future<void> assignDeptLead({
    required String departmentId,
    required String userId,
    required String post,
    String? replacingAssignmentId,
  }) async {
    final profile = _students.firstWhere((s) => s.id == userId);
    if (replacingAssignmentId != null && replacingAssignmentId.isNotEmpty) {
      leads.removeWhere((m) => m.id == replacingAssignmentId);
      removedIds.add(replacingAssignmentId);
    }
    leads.removeWhere((m) => m.userId == userId && m.post == post);
    leads.add(
      DeptCouncilAssignment(
        id: 'assign-${leads.length + 1}-$userId-$post',
        departmentId: departmentId,
        userId: userId,
        post: post,
        fullName: profile.fullName ?? 'Unknown',
        rollNo: profile.rollNo ?? '—',
        email: profile.email,
      ),
    );
  }

  @override
  Future<void> removeDeptLead(String assignmentId) async {
    removedIds.add(assignmentId);
    leads.removeWhere((m) => m.id == assignmentId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> pumpTab(
    WidgetTester tester,
    _FakeCouncilRepository repo,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          councilRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
          home: Scaffold(body: CouncilDepartmentsTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Default view keeps 2 rows (DR & ADR) plus Add DR / Add ADR options',
      (tester) async {
    final repo = _FakeCouncilRepository();
    await pumpTab(tester, repo);

    expect(find.text('DR'), findsOneWidget);
    expect(find.text('ADR'), findsOneWidget);
    expect(find.text('Unassigned'), findsNWidgets(2));
    expect(find.text('Add DR'), findsOneWidget);
    expect(find.text('Add ADR'), findsOneWidget);
  });

  testWidgets('Admin can add a second DR and ADR (e.g. male and female)',
      (tester) async {
    final repo = _FakeCouncilRepository(
      initialLeads: const [
        DeptCouncilAssignment(
          id: 'dr-1',
          departmentId: 'dept-cse',
          userId: 'user-a',
          post: 'dr',
          fullName: 'Aarav Sharma',
          rollNo: 'BT23CSE001',
          email: 'a@students.vnit.ac.in',
        ),
        DeptCouncilAssignment(
          id: 'adr-1',
          departmentId: 'dept-cse',
          userId: 'user-c',
          post: 'adr',
          fullName: 'Kabir Verma',
          rollNo: 'BT23CSE003',
          email: 'c@students.vnit.ac.in',
        ),
      ],
    );

    await pumpTab(tester, repo);

    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('Kabir Verma'), findsOneWidget);

    // Add a second DR via the "Add DR" button
    await tester.tap(find.text('Add DR'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Ananya');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ananya Rao'));
    await tester.pumpAndSettle();

    // Both DRs are now displayed alongside the existing ADR
    expect(find.text('DR'), findsNWidgets(2));
    expect(find.text('Aarav Sharma'), findsOneWidget);
    expect(find.text('Ananya Rao'), findsOneWidget);
    expect(find.text('ADR'), findsOneWidget);
    expect(find.text('Kabir Verma'), findsOneWidget);

    // Wait for the first SnackBar to dismiss before triggering the warning
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Duplicate assignment of Aarav as DR shows a warning and does not add
    await tester.tap(find.text('Add DR'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Aarav');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Aarav Sharma'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aarav Sharma is already assigned as DR'), findsOneWidget);
    expect(find.text('DR'), findsNWidgets(2));

    // Wait for the warning SnackBar to dismiss, then add a second ADR
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add ADR'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Meera');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Meera Joshi'));
    await tester.pumpAndSettle();

    expect(find.text('ADR'), findsNWidgets(2));
    expect(find.text('Kabir Verma'), findsOneWidget);
    expect(find.text('Meera Joshi'), findsOneWidget);
  });

  testWidgets(
      'Replace DR swaps only the selected row and preserves the other DR',
      (tester) async {
    final repo = _FakeCouncilRepository(
      initialLeads: const [
        DeptCouncilAssignment(
          id: 'dr-1',
          departmentId: 'dept-cse',
          userId: 'user-a',
          post: 'dr',
          fullName: 'Aarav Sharma',
          rollNo: 'BT23CSE001',
          email: 'a@students.vnit.ac.in',
        ),
        DeptCouncilAssignment(
          id: 'dr-2',
          departmentId: 'dept-cse',
          userId: 'user-b',
          post: 'dr',
          fullName: 'Ananya Rao',
          rollNo: 'BT23CSE002',
          email: 'b@students.vnit.ac.in',
        ),
      ],
    );

    await pumpTab(tester, repo);

    // Replace the first DR (Aarav) with Kabir
    await tester.tap(find.byTooltip('Replace DR').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Kabir');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kabir Verma'));
    await tester.pumpAndSettle();

    expect(find.text('Aarav Sharma'), findsNothing);
    expect(find.text('Kabir Verma'), findsOneWidget);
    expect(find.text('Ananya Rao'), findsOneWidget);
    expect(repo.removedIds, contains('dr-1'));
  });
}
