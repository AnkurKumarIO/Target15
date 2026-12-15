import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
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

  Widget buildHome(
      {required DevPreviewRole role,
      ThemeData? theme,
      Widget home = const MainPagePlaceholder()}) {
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
      child: MaterialApp(
        theme: theme,
        home: home,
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

  testWidgets('Editing a Council post starts with its saved audience',
      (tester) async {
    final post = CampusPostModel(
        id: 'existing',
        authorId: 'council',
        authorRole: 'Council Member',
        kind: PostKind.notice,
        title: 'Year meeting',
        body: 'Room 4',
        createdAt: DateTime(2026, 12, 15),
        audience: CampusPostAudience.secondYear);
    await tester.pumpWidget(buildHome(
        role: DevPreviewRole.councilMember,
        home: Scaffold(body: CreatePostSheet(existingPost: post))));
    await tester.pumpAndSettle();
    final field = find.byType(DropdownButtonFormField<CampusPostAudience>);
    expect(tester.state<FormFieldState<CampusPostAudience>>(field).value,
        post.audience);
  });

  for (final dark in [false, true]) {
    testWidgets(
        'Only Student Council can choose a campus post audience, dark=$dark',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(340, 760);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final theme = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
      await tester.pumpWidget(buildHome(role: DevPreviewRole.dr, theme: theme));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Post Notice or Event'));
      await tester.pumpAndSettle();
      expect(find.text('Audience'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
          buildHome(role: DevPreviewRole.councilMember, theme: theme));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Post Notice or Event'));
      await tester.pumpAndSettle();
      expect(find.text('Audience'), findsOneWidget);
      final field = find.byType(DropdownButtonFormField<CampusPostAudience>);
      expect(tester.state<FormFieldState<CampusPostAudience>>(field).value,
          CampusPostAudience.everyone);
      final postingAs = find.byType(DropdownButtonFormField<String>);
      await tester.tap(postingAs);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student').last);
      await tester.pumpAndSettle();
      expect(find.text('Audience'), findsNothing);
      await tester.tap(postingAs);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Council Member').last);
      await tester.pumpAndSettle();
      expect(find.text('Audience'), findsOneWidget);

      await tester.tap(field);
      await tester.pumpAndSettle();
      for (final option in CampusPostAudience.values.skip(1)) {
        expect(find.text(option.displayName), findsOneWidget);
      }
      await tester
          .tap(find.text(CampusPostAudience.departmentCouncil.displayName));
      await tester.pumpAndSettle();
      expect(tester.state<FormFieldState<CampusPostAudience>>(field).value,
          CampusPostAudience.departmentCouncil);
      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester
          .tap(find.text(CampusPostAudience.specificDr.displayName).last);
      await tester.pumpAndSettle();
      expect(find.text('Select one or more DR/ADRs'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNWidgets(2));
      final recipients = find.byType(CheckboxListTile);
      await tester.tap(recipients.first);
      await tester.pumpAndSettle();
      await tester.tap(recipients.last);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(recipients.first).value, isTrue);
      expect(tester.widget<CheckboxListTile>(recipients.last).value, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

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
