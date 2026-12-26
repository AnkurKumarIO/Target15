import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/dr/data/dr_providers.dart';
import 'package:college_buddy/features/dr/data/dr_repository.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_overview_tab.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/screens/create_post_sheet.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Client extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

ProviderContainer _buildDrContainer(DevPreviewRole role) {
  final client = _Client();
  final auth = _Auth();
  when(() => client.auth).thenReturn(auth);
  when(() => auth.currentUser).thenReturn(null);

  return ProviderContainer(
    overrides: [
      supabaseClientProvider.overrideWithValue(client),
      devModeProvider.overrideWith((_) => DevModeNotifier()..loginAsDev()),
      devRoleProvider.overrideWith((_) => DevRoleNotifier()..setRole(role)),
      drRosterProvider.overrideWith(
        (_) async => const DrRosterData(classes: [], members: []),
      ),
      departmentPostsProvider('cse').overrideWith((_) => Stream.value([])),
      drDeptStudentsStatsProvider.overrideWith(
        (_) async => DrDeptStudentsStats.fromRows([]),
      ),
      clubsListProvider.overrideWith((_) async => []),
    ],
  );
}

void main() {
  testWidgets(
      'DR overview places Post department notice above Post in main feed with same formatting and submits pending request for SC approval',
      (tester) async {
    const scope = DrScopeInfo(
      departmentId: 'cse',
      departmentCode: 'CSE',
      departmentName: 'Computer Science',
      post: 'dr',
      canPost: true,
    );

    final selected = <int>[];
    final container = _buildDrContainer(DevPreviewRole.dr);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: DrOverviewTab(scope: scope, onSwitchTab: selected.add),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final mainFeedText = find.text('Post in main feed');
    final deptNoticeText = find.text('Post department notice');
    expect(mainFeedText, findsOneWidget);
    expect(deptNoticeText, findsOneWidget);

    final mainFeedBtn =
        find.ancestor(of: mainFeedText, matching: find.byType(FilledButton));
    final deptNoticeBtn =
        find.ancestor(of: deptNoticeText, matching: find.byType(FilledButton));
    final mainFeedRect = tester.getRect(mainFeedBtn);
    final deptNoticeRect = tester.getRect(deptNoticeBtn);

    expect(deptNoticeRect.top, lessThan(mainFeedRect.top));
    expect(mainFeedRect.height, deptNoticeRect.height);

    expect(find.text('Manage department council'), findsNothing);
    expect(find.text('Student statistics'), findsNothing);
    for (final label in [
      'CRs & ACRs',
      'Department notices',
      'Mentorship',
      'Council messages'
    ]) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
    }
    expect(selected, [1, 2, 4, 3]);

    // Scroll into view & open composer
    await tester.ensureVisible(mainFeedBtn);
    await tester.pumpAndSettle();
    await tester.tap(mainFeedBtn);
    await tester.pumpAndSettle();

    expect(find.byType(CreatePostSheet), findsOneWidget);
    expect(find.text('Posting On Behalf Of (Optional)'), findsNothing);
    expect(find.text('Post as'), findsNothing);
    expect(
      find.text(
        'Your request goes to Student Council and publishes to the main feed after approval.',
      ),
      findsOneWidget,
    );

    // Fill Notice (no venue required) and submit
    await tester.tap(find.text('Notice'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(CreatePostSheet),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'CSE Tech Talk');
    await tester.enterText(fields.at(1), 'Guest lecture at 5 PM in Auditorium');
    await tester.ensureVisible(find.text('Submit Post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Post'));
    await tester.pumpAndSettle();

    expect(find.byType(CreatePostSheet), findsNothing);
    final created = container.read(devCampusPostOverridesProvider);
    expect(created, hasLength(1));
    expect(created.single.title, 'CSE Tech Talk');
    expect(created.single.authorRole, 'DR');
    expect(created.single.status, PostStatus.pending);
    expect(created.single.approvedBy, isNull);
  });

  testWidgets(
      'DR main feed submission still goes to SC approval even when user also holds Council role',
      (tester) async {
    const scope = DrScopeInfo(
      departmentId: 'cse',
      departmentCode: 'CSE',
      departmentName: 'Computer Science',
      post: 'dr',
      canPost: true,
    );

    final container = _buildDrContainer(DevPreviewRole.councilMember);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: DrOverviewTab(scope: scope, onSwitchTab: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final mainFeedBtn = find.ancestor(
      of: find.text('Post in main feed'),
      matching: find.byType(FilledButton),
    );
    await tester.ensureVisible(mainFeedBtn);
    await tester.pumpAndSettle();
    await tester.tap(mainFeedBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Notice'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(CreatePostSheet),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'Department Symposium');
    await tester.enterText(fields.at(1), 'Open for all students');
    await tester.ensureVisible(find.text('Submit Post'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Post'));
    await tester.pumpAndSettle();

    expect(find.byType(CreatePostSheet), findsNothing);
    final created = container.read(devCampusPostOverridesProvider);
    expect(created, hasLength(1));
    expect(created.single.authorRole, 'DR');
    expect(created.single.status, PostStatus.pending);
  });

  testWidgets('Hides Post in main feed when DR cannot post', (tester) async {
    const scope = DrScopeInfo(
      departmentId: 'cse',
      departmentCode: 'CSE',
      departmentName: 'Computer Science',
      post: 'adr',
      canPost: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          drRosterProvider.overrideWith(
            (_) async => const DrRosterData(classes: [], members: []),
          ),
          departmentPostsProvider('cse').overrideWith((_) => Stream.value([])),
          drDeptStudentsStatsProvider.overrideWith(
            (_) async => DrDeptStudentsStats.fromRows([]),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: DrOverviewTab(scope: scope, onSwitchTab: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Post in main feed'), findsNothing);
    expect(find.text('Post department notice'), findsNothing);
  });
}
