import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/admin/data/admin_providers.dart';
import 'package:college_buddy/features/admin/data/admin_repository.dart';
import 'package:college_buddy/features/admin/presentation/screens/admin_admins_tab.dart';
import 'package:college_buddy/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:college_buddy/features/admin/presentation/screens/admin_structure_tab.dart';
import 'package:college_buddy/features/admin/presentation/screens/admin_users_tab.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/council/data/council_providers.dart';
import 'package:college_buddy/features/council/data/council_repository.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _FakeAdminRepository extends Fake implements AdminRepository {
  _FakeAdminRepository({
    List<AdminUserRecord>? initialAdmins,
    List<AdminUserRecord>? initialElevated,
    List<DepartmentModel>? initialDepts,
  })  : admins = List.of(initialAdmins ?? const []),
        elevated = List.of(initialElevated ?? const []),
        depts = List.of(initialDepts ?? const []);

  final List<AdminUserRecord> admins;
  final List<AdminUserRecord> elevated;
  final List<DepartmentModel> depts;
  final List<ClassModel> classes = [];
  final List<(String userId, String role)> granted = [];
  final List<(String userId, String role)> removed = [];

  @override
  Future<List<AdminUserRecord>> getAdminUsers() async => List.of(admins);

  @override
  Future<List<AdminUserRecord>> getElevatedUsers() async => List.of(elevated);

  @override
  Future<List<DepartmentModel>> getDepartments() async => List.of(depts);

  @override
  Future<List<ClassModel>> getClassesForDept(String departmentId) async =>
      classes.where((c) => c.departmentId == departmentId).toList();

  @override
  Future<void> grantUserRole(
    String userId,
    String role, {
    String? portfolio,
  }) async {
    granted.add((userId, role));
    if (role == 'admin' && admins.every((a) => a.id != userId)) {
      admins.add(
        AdminUserRecord(
          id: userId,
          email: '$userId@students.vnit.ac.in',
          fullName: 'New Admin Candidate',
          rollNo: 'BT25CSE099',
          departmentCode: 'CSE',
          year: 2,
          isOnboarded: true,
          roles: const ['student', 'admin'],
        ),
      );
    }
    for (var i = 0; i < elevated.length; i++) {
      if (elevated[i].id == userId && !elevated[i].roles.contains(role)) {
        elevated[i] = AdminUserRecord(
          id: elevated[i].id,
          email: elevated[i].email,
          fullName: elevated[i].fullName,
          rollNo: elevated[i].rollNo,
          departmentCode: elevated[i].departmentCode,
          year: elevated[i].year,
          isOnboarded: elevated[i].isOnboarded,
          roles: [...elevated[i].roles, role],
        );
      }
    }
  }

  @override
  Future<void> removeUserRole(String userId, String role) async {
    removed.add((userId, role));
    if (role == 'admin') {
      admins.removeWhere((a) => a.id == userId);
    }
    for (var i = 0; i < elevated.length; i++) {
      if (elevated[i].id == userId) {
        elevated[i] = AdminUserRecord(
          id: elevated[i].id,
          email: elevated[i].email,
          fullName: elevated[i].fullName,
          rollNo: elevated[i].rollNo,
          departmentCode: elevated[i].departmentCode,
          year: elevated[i].year,
          isOnboarded: elevated[i].isOnboarded,
          roles: elevated[i].roles.where((r) => r != role).toList(),
        );
      }
    }
  }

  @override
  Future<void> createDepartment({
    required String name,
    required String code,
  }) async {
    depts.add(
      DepartmentModel(
        id: 'dept-${depts.length + 1}',
        name: name.trim(),
        code: code.trim().toUpperCase(),
      ),
    );
  }

  @override
  Future<void> createClass({
    required String departmentId,
    required int year,
    required String section,
  }) async {
    classes.add(
      ClassModel(
        id: 'cls-${classes.length + 1}',
        departmentId: departmentId,
        year: year,
        section: section.trim().toUpperCase(),
      ),
    );
  }
}

class _FakeCouncilRepo extends Fake implements CouncilRepository {
  @override
  Future<List<ProfileModel>> searchUsers(String query) async {
    return const [
      ProfileModel(
        id: 'cand-1',
        email: 'bt25cse099@students.vnit.ac.in',
        fullName: 'New Admin Candidate',
        rollNo: 'BT25CSE099',
      ),
    ];
  }

  @override
  Future<List<String>> getUserExistingPosts(String userId) async => const [];
}

void main() {
  late _MockSupabaseClient mockSupabase;
  late _MockGoTrueClient mockAuth;

  setUp(() {
    mockSupabase = _MockSupabaseClient();
    mockAuth = _MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);
    when(() => mockAuth.onAuthStateChange)
        .thenAnswer((_) => const Stream<AuthState>.empty());
  });

  testWidgets('AdminDashboardScreen includes the Admins tab', (tester) async {
    final repo = _FakeAdminRepository(
      initialAdmins: const [
        AdminUserRecord(
          id: 'dev-user-001',
          email: 'bt25cse006@students.vnit.ac.in',
          fullName: 'Admin One',
          rollNo: 'BT25CSE006',
          departmentCode: 'CSE',
          year: 2,
          isOnboarded: true,
          roles: ['student', 'admin'],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          adminRepositoryProvider.overrideWithValue(repo),
          devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
              (_) => DevRoleNotifier()..setRole(DevPreviewRole.admin)),
          overviewStatsProvider.overrideWith((_) async => const {}),
          adminStatsProvider.overrideWith((_) async => const AdminStats(
                totalStudents: 10,
                onboardedStudents: 10,
                totalDepartments: 1,
                totalClubs: 1,
                totalClasses: 1,
                pendingPosts: 0,
                totalPosts: 1,
              )),
          allClassesSummaryProvider.overrideWith((_) async => const []),
          pendingApprovalsProvider.overrideWith((_) => Stream.value(const [])),
          notificationsControllerProvider
              .overrideWith((_) => Stream.value(const [])),
        ],
        child: const MaterialApp(home: AdminDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Admins'), findsOneWidget);
    await tester.ensureVisible(find.text('Admins'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Admins'));
    await tester.pumpAndSettle();

    expect(find.text('System Admins (1)'), findsOneWidget);
    expect(find.text('Admin One'), findsOneWidget);
    expect(find.text('YOU'), findsOneWidget);
  });

  testWidgets(
      'AdminAdminsTab lists admins and requires confirmation to add or remove admins',
      (tester) async {
    final repo = _FakeAdminRepository(
      initialAdmins: const [
        AdminUserRecord(
          id: 'dev-user-001',
          email: 'bt25cse006@students.vnit.ac.in',
          fullName: 'Admin Self',
          rollNo: 'BT25CSE006',
          isOnboarded: true,
          roles: ['student', 'admin'],
        ),
        AdminUserRecord(
          id: 'adm-2',
          email: 'bt25ece085@students.vnit.ac.in',
          fullName: 'Admin Two',
          rollNo: 'BT25ECE085',
          isOnboarded: true,
          roles: ['student', 'admin'],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          adminRepositoryProvider.overrideWithValue(repo),
          councilRepositoryProvider.overrideWithValue(_FakeCouncilRepo()),
          devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
              (_) => DevRoleNotifier()..setRole(DevPreviewRole.admin)),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminAdminsTab())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('System Admins (2)'), findsOneWidget);
    expect(find.text('Admin Self'), findsOneWidget);
    expect(find.text('Admin Two'), findsOneWidget);
    // Only non-self admin shows Remove Admin button
    expect(find.byTooltip('Remove Admin'), findsOneWidget);

    // Tapping Remove Admin opens confirmation; Cancel leaves list unchanged
    await tester.tap(find.byTooltip('Remove Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Remove Admin'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.removed, isEmpty);
    expect(find.text('Admin Two'), findsOneWidget);

    // Confirming removes Admin Two
    await tester.tap(find.byTooltip('Remove Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove Admin'));
    await tester.pumpAndSettle();
    expect(repo.removed, [('adm-2', 'admin')]);
    expect(find.text('System Admins (1)'), findsOneWidget);

    // Add Admin searches candidate and asks for confirmation
    await tester.tap(find.text('Add Admin'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Candidate');
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Admin Candidate'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Add Admin'), findsNWidgets(2));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.granted, isEmpty);

    await tester.tap(find.text('Add Admin'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Candidate');
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Admin Candidate'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm Add Admin'));
    await tester.pumpAndSettle();

    expect(repo.granted, [('cand-1', 'admin')]);
    expect(find.text('System Admins (2)'), findsOneWidget);
  });

  testWidgets(
      'AdminUsersTab requires confirmation before granting or removing a role',
      (tester) async {
    final repo = _FakeAdminRepository(
      initialElevated: const [
        AdminUserRecord(
          id: 'u-2',
          email: 'bt25cse023@students.vnit.ac.in',
          fullName: 'Target Student',
          rollNo: 'BT25CSE023',
          isOnboarded: true,
          roles: ['student', 'student_mentor'],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          adminRepositoryProvider.overrideWithValue(repo),
          devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
              (_) => DevRoleNotifier()..setRole(DevPreviewRole.admin)),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminUsersTab())),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Target Student'));
    await tester.pumpAndSettle();

    // Scroll inside the sheet so Grant Role chips build into the ListView
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();

    // Grant Admin requires confirmation
    await tester.ensureVisible(find.text('+ Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Role Assignment'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.granted, isEmpty);

    await tester.ensureVisible(find.text('+ Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Grant'));
    await tester.pumpAndSettle();
    expect(repo.granted, [('u-2', 'admin')]);

    // Reopen sheet -> Remove role requires confirmation
    await tester.tap(find.text('Target Student'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Remove role').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove role').first);
    await tester.pumpAndSettle();
    expect(find.text('Remove Role?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.removed, isEmpty);

    await tester.ensureVisible(find.byTooltip('Remove role').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove role').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove Role'));
    await tester.pumpAndSettle();
    expect(repo.removed, [('u-2', 'student_mentor')]);
  });

  testWidgets(
      'AdminStructureTab requires confirmation before adding a department or section',
      (tester) async {
    final repo = _FakeAdminRepository(
      initialDepts: const [
        DepartmentModel(
          id: 'dept-1',
          name: 'Computer Science and Engineering',
          code: 'CSE',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          adminRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminStructureTab())),
      ),
    );
    await tester.pumpAndSettle();

    // Add Dept requires confirmation
    await tester.tap(find.text('Add Dept'));
    await tester.pumpAndSettle();
    final deptFields = find.byType(TextFormField);
    await tester.enterText(deptFields.at(0), 'Mechanical Engineering');
    await tester.enterText(deptFields.at(1), 'MECH');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Add Department'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(repo.depts, hasLength(1));

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Add'));
    await tester.pumpAndSettle();
    expect(repo.depts, hasLength(2));

    // Add Class Section requires confirmation
    await tester.tap(find.byTooltip('Add class section').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'A');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Add Section'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(repo.classes, isEmpty);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Add'));
    await tester.pumpAndSettle();
    expect(repo.classes, hasLength(1));
  });
}
