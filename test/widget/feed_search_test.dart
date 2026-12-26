import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_feed.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/screens/main_page_placeholder.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/screens/lf/feed_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

class _Client extends Fake implements SupabaseClient {}

void main() {
  ProviderContainer setup() {
    final scope = ProviderContainer(overrides: [
      devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
      supabaseClientProvider.overrideWithValue(_Client()),
      notificationsControllerProvider
          .overrideWith((_) => Stream.value(const [])),
    ]);
    addTearDown(scope.dispose);
    return scope;
  }

  Widget wrap(ProviderContainer scope, Widget home) =>
      UncontrolledProviderScope(
          container: scope, child: MaterialApp(home: home));

  testWidgets(
      'Home keeps club, kind and date filters when searching and clearing',
      (tester) async {
    final scope = setup();
    final day = DateTime(2026, 12, 20);
    scope.read(devCampusPostOverridesProvider.notifier).state = [
      for (final club in ['a', 'b'])
        CampusPostModel(
            id: club,
            authorId: 'one',
            kind: PostKind.event,
            title: 'Robotics $club',
            body: 'New workshop',
            clubId: club,
            clubName: 'Society',
            status: PostStatus.approved,
            startsAt: day,
            createdAt: day)
    ];
    final filter = FeedFilter(clubId: 'a', kind: PostKind.event, date: day);
    scope.read(campusFeedFilterProvider.notifier).state = filter;
    await tester.pumpWidget(wrap(scope, const MainPagePlaceholder()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search campus posts'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'SOCIETY workshop');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Robotics a'), findsOneWidget);
    expect(find.text('Robotics b'), findsNothing);
    expect(scope.read(campusSearchProvider), 'SOCIETY workshop');
    await tester.enterText(find.byType(TextField), 'unrelated');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('No matching posts'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Robotics a'), findsOneWidget);
    expect(scope.read(campusFeedFilterProvider), filter);
    expect(scope.read(campusSearchProvider), isEmpty);
  });

  testWidgets('Group search finds attachment names and resets on scope change',
      (tester) async {
    final scope = setup();
    Widget feed(String dept) => wrap(
        scope,
        Scaffold(
            body: GroupFeed(
          groupType: GroupType.tnp,
          scopeId: dept,
          canPost: false,
          readOnly: true,
          showMarkAsRead: false,
          emptyTitle: 'No updates',
          emptySubtitle: '',
          emptyIcon: Icons.inbox,
          postsAsync: AsyncData([
            GroupPostModel(
                id: 'one',
                authorId: 'a',
                groupType: GroupType.tnp,
                title: 'Acme',
                body: 'Internship',
                attachments: const [
                  PostAttachment(
                      name: '50%_offers.pdf', url: 'https://example.org/doc')
                ],
                createdAt: DateTime.now()),
            GroupPostModel(
                id: 'two',
                authorId: 'a',
                groupType: GroupType.tnp,
                title: 'Second company',
                body: 'Placement',
                createdAt: DateTime.now()),
          ]),
        )));
    await tester.pumpWidget(feed('one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search companies and opportunities'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '50%_Offers Acme');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Acme'), findsOneWidget);
    expect(find.text('Second company'), findsNothing);
    await tester.enterText(find.byType(TextField), 'old query');
    await tester.pumpWidget(feed('two'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Second company'), findsOneWidget);
    expect(find.text('Post'), findsNothing);
  });

  testWidgets('Lost and Found combines live search with the selected segment',
      (tester) async {
    final scope = setup();
    await tester.pumpWidget(wrap(scope, const LostFoundFeedScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Found'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'library ELECTRONICS');
    await tester.pumpAndSettle();
    expect(find.text('Found black AirPods case'), findsOneWidget);
    expect(find.text('Black AirPods Pro'), findsNothing);
    expect(find.text('Student ID card'), findsNothing);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Student ID card'), findsOneWidget);
    expect(find.text('Black AirPods Pro'), findsNothing);
  });
}
