import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/core/widgets/dashboard_grid.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/widgets/campus_post_card.dart';
import 'package:college_buddy/features/posts/post_layout.dart';
import 'package:college_buddy/models/post_model.dart' as lf;
import 'package:college_buddy/widgets/lf/feed_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  void setSize(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets(
      'All feed cards keep labels and actions at 320px with double text',
      (tester) async {
    setSize(tester, const Size(320, 640));
    final date = DateTime(2026, 12, 26);
    const author = 'Student with a long name';
    await tester.pumpWidget(ProviderScope(
        overrides: [
          devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
          currentUserProvider.overrideWithValue(devUser),
        ],
        child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
                body: MediaQuery(
                    data: const MediaQueryData(
                        size: Size(320, 640), textScaler: TextScaler.linear(2)),
                    child: SingleChildScrollView(
                        child: Column(children: [
                      CampusPostCard(
                          showMarkAsRead: false,
                          showStatusBadge: true,
                          highlightLabel: 'Department announcement',
                          post: CampusPostModel(
                              id: 'one',
                              authorId: 'a',
                              authorName: author,
                              kind: PostKind.event,
                              title: 'Annual meetup',
                              body: 'All students welcome',
                              status: PostStatus.approved,
                              createdAt: date,
                              venue: 'Auditorium')),
                      GroupPostCard(
                          showMarkAsRead: false,
                          post: GroupPostModel(
                              id: 'two',
                              authorId: 'a',
                              authorName: author,
                              groupType: GroupType.department,
                              body: 'Class notice',
                              isApproved: true,
                              createdAt: date)),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: FeedCard(
                              currentUserId: devUser.id,
                              currentUserName: author,
                              post: lf.PostModel(
                                  id: 'three',
                                  userId: devUser.id,
                                  userName: author,
                                  type: lf.PostType.lost,
                                  title: 'Lost calculator',
                                  description: 'White',
                                  category: 'Electronics and accessories',
                                  contactDetail: 'test@example.org',
                                  location: 'Main building',
                                  createdAt: date))),
                    ])))))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(PostSurface), findsNWidgets(3));
    expect(find.byTooltip('Save post'), findsNWidgets(3));
    expect(find.byTooltip('Post actions'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
  });
  testWidgets('Short empty state scrolls to recovery action', (tester) async {
    var cleared = false;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                height: 100,
                child: EmptyView(
                    title: 'No results',
                    subtitle: 'Try a new search',
                    actionLabel: 'Clear filters',
                    onAction: () => cleared = true)))));
    await tester.ensureVisible(find.text('Clear filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear filters'));
    expect(cleared, isTrue);
  });
  testWidgets('Dashboard metrics reflow from tablet row to stacked phone cards',
      (tester) async {
    setSize(tester, const Size(1280, 800));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ContentWidth.dashboard(
                child: DashboardGrid(metrics: true, children: [
      for (var i = 0; i < 4; i++) Text('Metric $i')
    ])))));
    expect(tester.getSize(find.byType(DashboardGrid)).width, 920);
    expect(tester.getTopLeft(find.text('Metric 0')).dy,
        tester.getTopLeft(find.text('Metric 3')).dy);
    tester.view.physicalSize = const Size(240, 640);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Metric 0')).dx,
        tester.getTopLeft(find.text('Metric 3')).dx);
    expect(tester.takeException(), isNull);
  });
}
