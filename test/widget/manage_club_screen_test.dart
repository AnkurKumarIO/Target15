import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/communities/presentation/screens/club_overview_tab.dart';
import 'package:college_buddy/features/communities/presentation/screens/clubs_screen.dart';
import 'package:college_buddy/features/roles/domain/club_member_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/presentation/screens/manage_club_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/communities/presentation/widgets/compose_post_sheet.dart';

class _MockProfiles extends Mock implements ProfileRepository {}

void main() {
  Future<void> pumpScreen(
    WidgetTester tester, {
    required DevPreviewRole devRole,
    bool studentView = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWith((_) =>
              CurrentProfileNotifier(_MockProfiles(), null, isDev: true)),
          unreadNotificationsProvider.overrideWithValue(const []),
          devModeProvider
              .overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
            (ref) => DevRoleNotifier()..setRole(devRole),
          ),
          studentViewModeProvider.overrideWith((ref) => studentView),
        ],
        child: const MaterialApp(home: ManageClubScreen(clubId: 'club-acm')),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Club head sees the roster and Add Member action',
      (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.clubHead);

    expect(find.text('Club A'), findsOneWidget);
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Club Posts'), findsOneWidget);
    expect(find.text('Followers'), findsOneWidget);
    expect(find.text('Create post'), findsOneWidget);
    expect(find.text('Manage members'), findsNothing);
    expect(find.text('Latest club post'), findsOneWidget);
    await tester.tap(find.text('Followers'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(find.text('Total members'));
    await tester.pumpAndSettle();
    expect(find.text('Add Member'), findsOneWidget);
    // Seeded dev roster
    expect(find.text('Student 01'), findsOneWidget);
    expect(find.text('Core Member'), findsAtLeast(1));
  });

  testWidgets('Plain student is blocked from managing', (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.student);

    expect(
      find.text(
        'Only the club head or a delegated core member can access this screen.',
      ),
      findsOneWidget,
    );
    expect(find.text('Add Member'), findsNothing);
  });

  testWidgets('Student View mode hides club powers from the head',
      (tester) async {
    await pumpScreen(
      tester,
      devRole: DevPreviewRole.clubHead,
      studentView: true,
    );

    expect(
      find.text(
        'Only the club head or a delegated core member can access this screen.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Core member sees scope banner and Add Member, not action sheets',
      (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.clubCoreMember);

    // Screen opens (they have canManage = true via can_manage_members)
    expect(
      find.text(
          'Only the club head or a delegated core member can access this screen.'),
      findsNothing,
    );
    // Scope banner is visible
    expect(
        find.text('You can add new members from the club\'s followers. '
            'Only the club head can promote, demote, or remove members.'),
        findsOneWidget);
    // Add Member button is present (scroll if needed below Post buttons)
    await tester.scrollUntilVisible(
      find.text('Add Member'),
      100,
      scrollable: find.descendant(
        of: find.byType(ClubOverviewTab),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add Member'), findsOneWidget);
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.text('Student 01'), findsOneWidget);
    // No chevron on member tiles (no action sheet)
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('core metric filters roster and search narrows results',
      (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.clubHead);
    await tester.tap(find.text('Core members'));
    await tester.pumpAndSettle();
    expect(find.text('Student 01'), findsOneWidget);
    expect(find.text('Student 02'), findsNothing);
    await tester.tap(find.text('Core only'));
    await tester.enterText(find.byType(TextField), 'student 02');
    await tester.pump();
    expect(find.text('Student 02'), findsOneWidget);
    expect(find.text('Student 01'), findsNothing);
  });

  testWidgets('Club roster remains searchable with a short keyboard viewport',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await pumpScreen(tester, devRole: DevPreviewRole.clubHead);
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 400);
    await tester.enterText(find.byType(TextField), 'absent');
    await tester.pumpAndSettle();
    expect(find.text('No matching members').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Clear search'), findsNothing);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('Student 01'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create post opens a direct update scoped to the managed club',
      (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.clubHead);
    await tester.tap(find.text('Create post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post club update'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<ComposePostSheet>(find.byType(ComposePostSheet)).scopeId,
        'club-acm');
  });

  testWidgets('posts tab opens the composer for this club', (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.clubHead);
    await tester.ensureVisible(find.text('Club Posts'));
    await tester.tap(find.text('Club Posts'));
    await tester.pumpAndSettle();
    expect(find.text('Hackathon – Sign Up Now'), findsOneWidget);
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<ComposePostSheet>(find.byType(ComposePostSheet)).scopeId,
        'club-acm');
  });

  const dualRoles = UserRolesState(roles: [], clubRoles: [
    ClubMemberModel(
        id: '1', userId: 'test', clubId: 'club-music', role: 'head'),
    ClubMemberModel(id: '2', userId: 'test', clubId: 'club-acm', role: 'head'),
    ClubMemberModel(
        id: '3',
        userId: 'test',
        clubId: 'club-ieee',
        role: 'core_member',
        canManageMembers: true),
    ClubMemberModel(
        id: '4',
        userId: 'test',
        clubId: 'club-lit',
        role: 'core_member',
        canPost: true),
  ]);

  test('single assignment opens directly, several go to the club selector', () {
    expect(AppRoutes.clubEntry(dualRoles.coreManagedClubIds),
        '/clubs/club-ieee/manage');
    expect(AppRoutes.clubEntry(dualRoles.clubsLedBy), AppRoutes.clubs);
  });

  testWidgets('managed clubs are alphabetical and isolated by role',
      (tester) async {
    final container = ProviderContainer(overrides: [
      devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
      effectiveUserRolesProvider.overrideWithValue(const AsyncData(dualRoles)),
      clubHeadViewModeProvider.overrideWith((ref) => true),
      activeClubRoleTypeProvider.overrideWith((ref) => 'head'),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: ClubsScreen()))));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(tester.getTopLeft(find.text('Club A')).dy,
        lessThan(tester.getTopLeft(find.text('Club D')).dy));
    container.read(activeClubRoleTypeProvider.notifier).state = 'core';
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('Club B'), findsOneWidget);
  });

  testWidgets('delegated roster access alone does not grant posting rights',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides: [
      currentProfileProvider.overrideWith(
          (_) => CurrentProfileNotifier(_MockProfiles(), null, isDev: true)),
      devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
      effectiveUserRolesProvider.overrideWithValue(const AsyncData(dualRoles)),
      unreadNotificationsProvider.overrideWithValue(const []),
    ], child: const MaterialApp(home: ManageClubScreen(clubId: 'club-ieee'))));
    await tester.pumpAndSettle();
    expect(find.text('Add Member'), findsOneWidget);
    expect(find.text('Create post'), findsNothing);
    expect(find.text('Latest club post'), findsNothing);
    expect(find.text('Post club update'), findsNothing);
    expect(find.text('Post in main feed'), findsNothing);
    await tester.ensureVisible(find.text('Club Posts'));
    await tester.tap(find.text('Club Posts'));
    await tester.pumpAndSettle();
    expect(find.text('Post'), findsNothing);
    expect(find.text('No club posts yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Post in main feed opens CreatePostSheet with clubId and SC approval',
      (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.clubHead);
    await tester.tap(find.text('Create post'));
    await tester.pumpAndSettle();
    expect(find.text('Post club update'), findsOneWidget);
    await tester.ensureVisible(find.text('Post in main feed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post in main feed'));
    await tester.pumpAndSettle();

    expect(find.text('Create Campus Post'), findsOneWidget);
    expect(
      find.text(
        'Your request goes to Student Council and publishes to the main feed after approval.',
      ),
      findsOneWidget,
    );
  });
}
