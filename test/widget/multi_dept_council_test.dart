import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/presentation/screens/dept_notices_feed_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/dept_switcher_bar.dart';
import 'package:college_buddy/features/dr/data/dr_repository.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_dashboard_screen.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/dept_council_member_model.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _FakeProfileRepository implements ProfileRepository {
  _FakeProfileRepository(this._profile);
  final ProfileModel _profile;

  @override
  Future<ProfileModel?> getProfile(String userId) async => _profile;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('resolveActiveDeptId prefers selected -> profile -> first', () {
    expect(
      resolveActiveDeptId(
        availableDeptIds: const ['dept-cse', 'dept-ece'],
        selectedDeptId: 'dept-ece',
        profileDeptId: 'dept-cse',
      ),
      'dept-ece',
    );
    expect(
      resolveActiveDeptId(
        availableDeptIds: const ['dept-cse', 'dept-ece'],
        selectedDeptId: null,
        profileDeptId: 'dept-ece',
      ),
      'dept-ece',
    );
    expect(
      resolveActiveDeptId(
        availableDeptIds: const ['dept-cse', 'dept-ece'],
        selectedDeptId: 'dept-unknown',
        profileDeptId: 'dept-other',
      ),
      'dept-cse',
    );
  });

  test('DrRepository.resolveAllDrScopes returns all lead departments',
      () async {
    final repo = DrRepository(_MockSupabaseClient());
    final rolesState = UserRolesState(
      roles: const [
        UserRoleModel(id: 'r1', userId: 'u1', role: AppRole.student),
      ],
      deptCouncilRoles: [
        DeptCouncilMemberModel(
          id: 'dc-1',
          departmentId: 'dept-cse',
          userId: 'u1',
          post: 'dr',
          canPost: true,
          canPostDeptNotices: true,
          canManageMembers: true,
          createdAt: DateTime(2026),
        ),
        DeptCouncilMemberModel(
          id: 'dc-2',
          departmentId: 'dept-ece',
          userId: 'u1',
          post: 'dr',
          canPost: true,
          canPostDeptNotices: true,
          canManageMembers: true,
          createdAt: DateTime(2026),
        ),
      ],
    );

    final scopes = await repo.resolveAllDrScopes(
      profile: null,
      rolesState: rolesState,
      isDev: true,
    );

    expect(
        scopes.map((s) => s.departmentId).toList(), ['dept-cse', 'dept-ece']);
    expect(scopes.map((s) => s.departmentCode).toList(), ['CSE', 'ECE']);
  });

  testWidgets('DrDashboardScreen shows department switcher for multi-dept DR',
      (tester) async {
    final rolesState = UserRolesState(
      roles: const [
        UserRoleModel(id: 'r1', userId: 'u1', role: AppRole.student),
      ],
      deptCouncilRoles: [
        DeptCouncilMemberModel(
          id: 'dc-1',
          departmentId: 'dept-cse',
          userId: 'u1',
          post: 'dr',
          canPost: true,
          canPostDeptNotices: true,
          canManageMembers: true,
          createdAt: DateTime(2026),
        ),
        DeptCouncilMemberModel(
          id: 'dc-2',
          departmentId: 'dept-ece',
          userId: 'u1',
          post: 'dr',
          canPost: true,
          canPostDeptNotices: true,
          canManageMembers: true,
          createdAt: DateTime(2026),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(_MockSupabaseClient()),
          devModeProvider
              .overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          effectiveUserRolesProvider
              .overrideWith((ref) => AsyncValue.data(rolesState)),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              _FakeProfileRepository(
                const ProfileModel(
                  id: 'u1',
                  email: 'dr@students.vnit.ac.in',
                  fullName: 'Multi DR',
                  departmentId: 'dept-cse',
                  department: DepartmentModel(
                    id: 'dept-cse',
                    code: 'CSE',
                    name: 'Computer Science and Engineering',
                  ),
                ),
              ),
              'u1',
              userEmail: 'dr@students.vnit.ac.in',
            ),
          ),
          unreadNotificationsCountProvider.overrideWith((ref) => 0),
          departmentPostsProvider
              .overrideWith((ref, id) => Stream.value(const [])),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const DrDashboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ChoiceChip, 'CSE'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'ECE'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'ECE'));
    await tester.pumpAndSettle();

    final eceChip =
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'ECE'));
    expect(eceChip.selected, isTrue);
  });

  testWidgets(
      'Department Council switches role, search and posting rights by department',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(340, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final rolesState = UserRolesState(
      roles: const [
        UserRoleModel(id: 'r1', userId: 'u1', role: AppRole.student),
      ],
      deptCouncilRoles: [
        DeptCouncilMemberModel(
          id: 'dc-1',
          departmentId: 'dept-cse',
          userId: 'u1',
          post: 'tech_sec',
          canPost: true,
          canPostDeptNotices: true,
          canManageMembers: false,
          createdAt: DateTime(2026),
        ),
        DeptCouncilMemberModel(
          id: 'dc-2',
          departmentId: 'dept-ece',
          userId: 'u1',
          post: 'cultural_secretary',
          canPost: true,
          canPostDeptNotices: false,
          canManageMembers: false,
          createdAt: DateTime(2026),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(_MockSupabaseClient()),
          devModeProvider
              .overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          effectiveUserRolesProvider
              .overrideWith((ref) => AsyncValue.data(rolesState)),
          currentProfileProvider.overrideWith(
            (ref) => CurrentProfileNotifier(
              _FakeProfileRepository(
                const ProfileModel(
                  id: 'u1',
                  email: 'member@students.vnit.ac.in',
                  fullName: 'Multi Member',
                  departmentId: 'dept-cse',
                ),
              ),
              'u1',
              userEmail: 'member@students.vnit.ac.in',
            ),
          ),
          unreadNotificationsCountProvider.overrideWith((ref) => 0),
          departmentPostsProvider
              .overrideWith((ref, id) => Stream.value(const [])),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: const DeptNoticesFeedScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Technical Secretary'), findsOneWidget);
    expect(find.text('Cultural Secretary'), findsNothing);
    expect(find.text('Publishing access'), findsNothing);
    expect(find.text('Post'), findsOneWidget);
    expect(find.text('Department notices'), findsOneWidget);
    expect(find.byTooltip('Search department notices'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'CSE'), findsOneWidget);
    await tester.tap(find.byTooltip('Search department notices'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'old department');
    await tester.tap(find.widgetWithText(ChoiceChip, 'ECE'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Cultural Secretary'), findsOneWidget);
    expect(find.text('Technical Secretary'), findsNothing);
    expect(find.text('ECE · View only'), findsOneWidget);
    expect(find.text('Post'), findsNothing);
    expect(find.byTooltip('Search department notices'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'CSE'));
    await tester.pumpAndSettle();
    expect(find.text('Post'), findsOneWidget);
    expect(find.textContaining('View only'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'ECE'), findsOneWidget);
  });
}
