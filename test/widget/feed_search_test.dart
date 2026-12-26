import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/class_schedule.dart';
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
    expect(find.byType(CampusBanner), findsOneWidget);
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

  testWidgets('Class timetable and search share a single notices heading',
      (tester) async {
    final scope = setup();
    await tester.pumpWidget(wrap(
        scope,
        const Scaffold(
            body: GroupFeed(
          groupType: GroupType.classGroup,
          headerWidget: ClassSchedule(posts: [], cohort: 'CSE · Year 3 · A'),
          postsAsync: AsyncData([]),
          canPost: false,
          emptyTitle: 'No notices yet',
          emptySubtitle: '',
          emptyIcon: Icons.inbox,
        ))));
    await tester.pumpAndSettle();
    final title = find.text('Class notices');
    final icon = find.byTooltip('Search class notices');
    expect(title, findsOneWidget);
    expect(find.text('Class Announcements'), findsNothing);
    expect(tester.getCenter(title).dy, closeTo(tester.getCenter(icon).dy, 1));
    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(title, findsNothing);
    expect(find.byType(ClassSchedule), findsOneWidget);
    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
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
          headerWidget: const Text('Placement office'),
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
    final icon = find.byTooltip('Search companies and opportunities');
    final title = find.text('Opportunities & Notices');
    final intro = find.text('Placement office');
    expect(
        tester.getBottomLeft(intro).dy, lessThan(tester.getCenter(title).dy));
    expect(tester.getCenter(icon).dx, greaterThan(tester.getCenter(title).dx));
    await tester.tap(icon);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '50%_Offers Acme');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(intro).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(TextField)).dy));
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

  testWidgets('Search stays pinned while scrolling and closes in place',
      (tester) async {
    final scope = setup();
    await tester.pumpWidget(wrap(
        scope,
        Scaffold(
            body: GroupFeed(
          groupType: GroupType.sports,
          headerWidget:
              const SizedBox(height: 100, child: Text('Sports office')),
          canPost: false,
          showMarkAsRead: false,
          emptyTitle: 'No updates',
          emptySubtitle: '',
          emptyIcon: Icons.inbox,
          postsAsync: AsyncData([
            for (var i = 0; i < 15; i++)
              GroupPostModel(
                  id: 'p$i',
                  authorId: 'a',
                  groupType: GroupType.sports,
                  title: 'Game $i',
                  body: 'Football',
                  createdAt: DateTime.now()),
          ]),
        ))));
    await tester.pumpAndSettle();
    final icon = find.byTooltip('Search sports notices');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(tester.getCenter(icon).dy, inInclusiveRange(0, 56));
    await tester.tap(icon);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Football');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -220));
    await tester.pumpAndSettle();
    expect(
        tester.getCenter(find.byType(TextField)).dy, inInclusiveRange(0, 56));
    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(icon.hitTestable(), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('Lost and Found combines live search with the selected segment',
      (tester) async {
    final scope = setup();
    await tester.pumpWidget(wrap(scope, const LostFoundFeedScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Find what’s missing'), findsNothing);
    expect(
        find.descendant(
            of: find.byType(AppBar), matching: find.textContaining(' open')),
        findsOneWidget);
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
