import 'package:college_buddy/features/about/about_screen.dart';
import 'package:college_buddy/features/about/team_credits.dart';
import 'package:college_buddy/features/admin/presentation/screens/admin_team_tab.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Admin publishes, moves and removes a public credit',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(overrides: [
      devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
      devRoleProvider.overrideWith(
          (_) => DevRoleNotifier()..setRole(DevPreviewRole.admin)),
      installedVersionProvider.overrideWith((_) async => '1.0.15'),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            home: Scaffold(
                appBar: AppBar(actions: [
                  Builder(
                      builder: (context) => TextButton(
                          onPressed: () => AboutScreen.open(context),
                          child: const Text('About')))
                ]),
                body: const AdminTeamTab()))));
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      final target = find.text(text).last;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Add credit');
    await tap('Save credit');
    expect(find.text('Enter a name.'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Example Person');
    await tester.enterText(fields.at(1), 'App design');
    await tester.enterText(fields.at(2), 'example-user');
    await tester.enterText(fields.at(3), 'example-person');
    await tester.enterText(fields.at(4), '12');
    await tap('Save credit');
    await tap('Confirm');
    expect(find.text('12'), findsOneWidget);
    await tap('Example Person');
    await tap('Development team');
    await tap('Contributors');
    await tap('Save credit');
    await tap('Confirm');
    final rows = await container.read(teamRepositoryProvider).load();
    expect(rows.single.section, CreditSection.contributors);
    expect(rows.single.github, 'example-user');
    await tap('About');
    await tap('Development Team');
    expect(find.text('Example Person'), findsOneWidget);
    expect(find.text('App design'), findsOneWidget);
    expect(find.text('LinkedIn'), findsOneWidget);
    expect(find.text('GitHub'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    await tap('Example Person');
    await tap('Remove credit');
    await tap('Cancel');
    await tap('Remove credit');
    await tap('Remove');
    expect(find.text('Example Person'), findsNothing);
    expect(await container.read(teamRepositoryProvider).load(), isEmpty);
    container.read(studentViewModeProvider.notifier).state = true;
    await tester.pumpAndSettle();
    expect(find.text('Add credit'), findsNothing);
  });

  testWidgets('Non-admin users cannot manage team credits', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: [
      effectiveUserRolesProvider
          .overrideWithValue(const AsyncData(UserRolesState.empty())),
    ], child: const MaterialApp(home: Scaffold(body: AdminTeamTab()))));
    expect(find.text('Admin access required.'), findsOneWidget);
  });
}
