import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/screens/create_post_sheet.dart';
import 'package:college_buddy/features/main_page/presentation/screens/main_page_placeholder.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  late _MockSupabaseClient mockSupabase;
  late _MockGoTrueClient mockAuth;

  setUp(() {
    mockSupabase = _MockSupabaseClient();
    mockAuth = _MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);
    when(() => mockAuth.onAuthStateChange).thenAnswer(
      (_) => const Stream<AuthState>.empty(),
    );
  });

  Widget buildHome({required DevPreviewRole role}) {
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        campusFeedProvider.overrideWith((ref) => Stream.value([])),
        pendingApprovalsProvider.overrideWith((ref) => Stream.value([])),
      ],
    );
    addTearDown(container.dispose);
    container.read(devModeProvider.notifier).loginAsDev();
    container.read(devRoleProvider.notifier).setRole(role);

    return UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: MainPagePlaceholder(),
      ),
    );
  }

  testWidgets('Normal student does not see Post Notice or Event or My Posts',
      (tester) async {
    await tester.pumpWidget(buildHome(role: DevPreviewRole.student));
    await tester.pumpAndSettle();

    expect(find.text('Campus Announcements'), findsOneWidget);
    expect(find.byTooltip('Post Notice or Event'), findsNothing);
    expect(find.text('My Posts'), findsNothing);
  });

  testWidgets(
      'CR does not see Post Notice or Event or My Posts on normal Home screen',
      (tester) async {
    await tester.pumpWidget(buildHome(role: DevPreviewRole.cr));
    await tester.pumpAndSettle();

    expect(find.text('Campus Announcements'), findsOneWidget);
    expect(find.byTooltip('Post Notice or Event'), findsNothing);
    expect(find.text('My Posts'), findsNothing);
  });

  testWidgets(
      'Other leadership role holders still see Post Notice or Event and can open CreatePostSheet',
      (tester) async {
    for (final role in [
      DevPreviewRole.dr,
      DevPreviewRole.clubHead,
      DevPreviewRole.councilMember,
      DevPreviewRole.admin,
    ]) {
      await tester.pumpWidget(buildHome(role: role));
      await tester.pumpAndSettle();

      expect(
        find.byTooltip('Post Notice or Event'),
        findsOneWidget,
        reason: 'Expected post button for $role',
      );
      expect(
        find.text('My Posts'),
        findsOneWidget,
        reason: 'Expected My Posts button for $role',
      );
    }

    await tester.tap(find.byTooltip('Post Notice or Event'));
    await tester.pumpAndSettle();
    expect(find.byType(CreatePostSheet), findsOneWidget);
    expect(find.text('Post as'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    Navigator.of(tester.element(find.byType(CreatePostSheet))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(CreatePostSheet), findsNothing);
    // Flush Riverpod's deferred disposal after the sheet unmounts.
    await tester.pump(Duration.zero);
  });

  testWidgets('Only Student Council can choose a campus post audience',
      (tester) async {
    await tester.pumpWidget(buildHome(role: DevPreviewRole.dr));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post Notice or Event'));
    await tester.pumpAndSettle();
    expect(find.text('Audience'), findsNothing);

    await tester.pumpWidget(buildHome(role: DevPreviewRole.councilMember));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post Notice or Event'));
    await tester.pumpAndSettle();

    expect(find.text('Audience'), findsOneWidget);
    expect(
      find.byType(DropdownButtonFormField<CampusPostAudience>),
      findsOneWidget,
    );
    await tester.tap(find.byType(DropdownButtonFormField<CampusPostAudience>));
    await tester.pumpAndSettle();
    expect(find.text('First year (all departments)'), findsOneWidget);
    expect(find.text('Second year (all departments)'), findsOneWidget);
    expect(find.text('Third year (all departments)'), findsOneWidget);
    expect(
      find.text('Department Council (DR/ADR, all departments)'),
      findsOneWidget,
    );
  });

  testWidgets(
      'Student Council member does not see pending approval banner on normal Home screen',
      (tester) async {
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
        campusFeedProvider.overrideWith((ref) => Stream.value([])),
        pendingApprovalsProvider.overrideWith(
          (ref) => Stream.value([
            CampusPostModel(
              id: 'pending-1',
              authorId: 'u-1',
              kind: PostKind.notice,
              title: 'Pending Notice',
              body: 'Awaiting review',
              status: PostStatus.pending,
              createdAt: DateTime(2026),
            ),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(devModeProvider.notifier).loginAsDev();
    container
        .read(devRoleProvider.notifier)
        .setRole(DevPreviewRole.councilMember);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: MainPagePlaceholder()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('awaiting Council review'), findsNothing);
    expect(
      find.text('Council Approvals: Review submissions'),
      findsNothing,
    );
  });
}
