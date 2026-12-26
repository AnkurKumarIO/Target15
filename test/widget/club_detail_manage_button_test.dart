import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/club_model.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/presentation/screens/club_detail_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget buildApp(DevPreviewRole role, {String clubId = 'club-acm'}) {
    return ProviderScope(
      overrides: [
        devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
        devRoleProvider.overrideWith(
          (ref) => DevRoleNotifier()..setRole(role),
        ),
        studentViewModeProvider.overrideWith((ref) => false),
      ],
      child: MaterialApp(home: ClubDetailScreen(clubId: clubId)),
    );
  }

  testWidgets('Long descriptions expand and collapse above club updates',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
        clubsListProvider.overrideWith((ref) async => const [
              ClubModel(
                  id: 'club-acm',
                  name: 'ACM',
                  status: 'active',
                  description:
                      'Workshops\nTalks\nCompetitions\nMore at https://example.org')
            ]),
      ],
      child: const MaterialApp(home: ClubDetailScreen(clubId: 'club-acm')),
    ));
    await tester.pumpAndSettle();
    final description = find.byType(LinkifiedText).first;
    expect(tester.widget<LinkifiedText>(description).maxLines, 3);
    await tester.tap(find.text('Read more'));
    await tester.pumpAndSettle();
    expect(tester.widget<LinkifiedText>(description).maxLines, isNull);
    await tester.tap(find.text('Show less'));
    await tester.pumpAndSettle();
    expect(tester.widget<LinkifiedText>(description).maxLines, 3);
    expect(find.byTooltip('Search club posts'), findsOneWidget);
  });

  testWidgets('Club head sees the Manage button on their club', (tester) async {
    await tester.pumpWidget(buildApp(DevPreviewRole.clubHead));
    await tester.pumpAndSettle();

    expect(find.text('Manage'), findsOneWidget);
    // Compose / posting rights also come from the head row.
    expect(find.byIcon(Icons.manage_accounts_outlined), findsOneWidget);
  });

  testWidgets('Non-head student sees no Manage button', (tester) async {
    await tester.pumpWidget(buildApp(DevPreviewRole.student));
    await tester.pumpAndSettle();

    expect(find.text('Manage'), findsNothing);
    expect(find.byTooltip('Edit Instagram link'), findsNothing);
  });

  testWidgets(
      'Student sees Instagram button with logo and launches Instagram URL',
      (tester) async {
    String? launchedUrl;
    debugOpenExternalUrlOverride = (_, rawUrl) async {
      launchedUrl = rawUrl;
    };
    addTearDown(() => debugOpenExternalUrlOverride = null);

    await tester.pumpWidget(buildApp(DevPreviewRole.student));
    await tester.pumpAndSettle();

    expect(find.text('Instagram'), findsOneWidget);
    expect(find.byType(InstagramLogoIcon), findsOneWidget);

    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    expect(launchedUrl, 'https://www.instagram.com/example_club_a/');
  });

  testWidgets(
      'Student still sees Instagram button when club has no link yet and gets info message',
      (tester) async {
    await tester.pumpWidget(
      buildApp(DevPreviewRole.student, clubId: 'club-ieee'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Instagram'), findsOneWidget);
    expect(find.byType(InstagramLogoIcon), findsOneWidget);
    expect(find.text('Add Instagram'), findsNothing);
    expect(find.byTooltip('Edit Instagram link'), findsNothing);

    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    expect(
      find.text('Instagram link has not been added by the club head yet.'),
      findsOneWidget,
    );
  });

  testWidgets('Club head can edit Instagram link and launch updated URL',
      (tester) async {
    String? launchedUrl;
    debugOpenExternalUrlOverride = (_, rawUrl) async {
      launchedUrl = rawUrl;
    };
    addTearDown(() => debugOpenExternalUrlOverride = null);

    await tester.pumpWidget(buildApp(DevPreviewRole.clubHead));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Edit Instagram link'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit Instagram link'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.last, '@example_club_updated');
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Changes'));
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    expect(launchedUrl, 'https://www.instagram.com/example_club_updated/');
  });
}
