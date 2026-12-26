import 'package:college_buddy/features/council/data/council_repository.dart';
import 'package:college_buddy/features/council/presentation/screens/council_clubs_tab.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/clubs_screen.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/saved/saved_items.dart';
import 'package:college_buddy/features/saved/saved_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Clubs extends Fake implements CouncilRepository {
  String category = 'Others';
  @override
  Future<List<ClubHeadAssignment>> getClubsWithHeads() async => [
        ClubHeadAssignment(
            clubMemberId: '',
            clubId: 'a',
            clubName: 'Book Club',
            category: category)
      ];
  @override
  Future<void> setClubCategory(String id, String value) async {
    expect(id, 'a');
    category = value;
  }
}

void main() {
  for (final admin in [false, true]) {
    testWidgets('Club category selection persists (admin=$admin)',
        (tester) async {
      final repo = _Clubs();
      await tester.pumpWidget(ProviderScope(
          overrides: [
            councilRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
              home: Scaffold(body: CouncilClubsTab(confirmActions: admin)))));
      await tester.pumpAndSettle();
      expect(find.text('Clubs (1)'), findsOneWidget);
      expect(find.text('New Club'), findsOneWidget);
      await tester.tap(find.byTooltip('Change category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Literary'));
      await tester.pumpAndSettle();
      if (admin) {
        expect(repo.category, 'Others');
        await tester.tap(find.text('Move club'));
        await tester.pumpAndSettle();
      }
      expect(repo.category, 'Literary');
      expect(find.text('Literary'), findsOneWidget);
    });
  }

  ProviderContainer preview() => ProviderContainer(overrides: [
        devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
        notificationsControllerProvider
            .overrideWith((_) => Stream.value(const [])),
      ]);

  testWidgets('Club search combines category, description and follow changes',
      (tester) async {
    final scope = preview();
    addTearDown(scope.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: scope, child: const MaterialApp(home: ClubsScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Explore clubs'), findsNothing);
    expect(tester.getBottomLeft(find.byType(TextField)).dy,
        lessThan(tester.getTopLeft(find.text('Technical · 2')).dy));
    expect(find.text('Technical · 2'), findsOneWidget);
    await tester.tap(find.text('Technical'));
    await tester.enterText(find.byType(TextField), 'ENGINEERS technical');
    await tester.pumpAndSettle();
    expect(find.text('Club B'), findsOneWidget);
    expect(find.text('Club A'), findsNothing);
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilterChip));
    await tester.pumpAndSettle();
    expect(find.text('Club B'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Following'));
    await tester.pumpAndSettle();
    expect(find.text('Club B'), findsNothing);
    await tester.tap(find.text('Show all clubs'));
    await tester.pumpAndSettle();
    expect(find.text('Technical · 2'), findsOneWidget);
  });

  testWidgets('Save post, file and link independently, search, open and unsave',
      (tester) async {
    final scope = preview();
    addTearDown(scope.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final post = GroupPostModel(
        id: 'g',
        authorId: 'a',
        groupType: GroupType.mentorYear,
        title: 'Exam update',
        body: 'Revised timetable',
        isApproved: true,
        createdAt: DateTime.now(),
        attachments: const [
          PostAttachment(name: 'May.pdf', url: 'https://example.org/may.pdf')
        ],
        links: const [
          PostLink(url: 'https://example.org', label: 'Exam portal')
        ]);
    Widget wrap(Widget home) => UncontrolledProviderScope(
        container: scope, child: MaterialApp(home: home));
    await tester.pumpWidget(wrap(Scaffold(
        body: GroupPostCard(
            post: post, allowDelete: false, showMarkAsRead: false))));
    await tester.pumpAndSettle();
    for (final name in ['post', 'document', 'link']) {
      await tester.tap(find.byTooltip('Save $name'));
      await tester.pumpAndSettle();
    }
    expect(scope.read(devSavedProvider), hasLength(3));
    await tester.pumpWidget(wrap(const SavedScreen()));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove from Saved Items'), findsNWidgets(3));
    final filters = find.byTooltip('Filter by source or date');
    expect(find.text('Date saved'), findsNothing);
    await tester.tap(filters);
    await tester.pumpAndSettle();
    expect(find.text('Date saved'), findsOneWidget);
    await tester.tap(find.text('All sources'));
    await tester.pumpAndSettle();
    await tester.tap(
        find.text(scope.read(devSavedProvider).values.first.sourceLabel).last);
    await tester.pumpAndSettle();
    await tester.tap(filters);
    await tester.pumpAndSettle();
    expect(find.text('Date saved'), findsNothing);
    await tester.tap(find.text('Documents'));
    await tester.enterText(find.byType(TextField), 'may.PDF');
    await tester.pumpAndSettle();
    expect(find.text('May.pdf'), findsOneWidget);
    expect(find.text('Exam portal'), findsNothing);
    await tester.tap(find.byTooltip('Remove from Saved Items'));
    await tester.pumpAndSettle();
    expect(scope.read(devSavedProvider), hasLength(2));
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    String? url;
    debugOpenExternalUrlOverride = (_, value) async {
      url = value;
    };
    addTearDown(() => debugOpenExternalUrlOverride = null);
    await tester.tap(find.text('Exam portal'));
    await tester.pumpAndSettle();
    expect(url, 'https://example.org');
    await tester.enterText(find.byType(TextField), 'revised timetable');
    await tester.pumpAndSettle();
    expect(find.text('Exam update'), findsOneWidget);
    expect(find.text('May.pdf'), findsNothing);
  });

  test('Saved rows resolve the selected URL after attachments are reordered',
      () {
    final item = SavedItem.fromJson({
      'group_id': 'one',
      'kind': 'document',
      'resource_url': 'target',
      'saved_at': '2026-12-01',
      'group': {
        'id': 'one',
        'author_id': 'two',
        'group_type': 'tnp',
        'title': 'Recruitment',
        'body': 'Apply today',
        'created_at': '2026-12-01',
        'attachments': [
          {'url': 'other', 'name': 'old.pdf'},
          {'url': 'target', 'name': 'current.pdf'}
        ]
      },
    });
    expect(item.title, 'current.pdf');
    expect(item.matches('current TNP'), isTrue);
    expect(item.matches('old.pdf'), isFalse);
  });
}
