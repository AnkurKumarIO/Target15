import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_council_messages_tab.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Council messages are recipient-scoped and hidden in student view',
      () async {
    final posts = [
      CampusPostModel(
        id: 'targeted',
        authorId: 'sc-user',
        authorRole: 'Council Member',
        audience: CampusPostAudience.specificDr,
        audienceTargetIds: const ['dev-user-001'],
        kind: PostKind.notice,
        title: 'Targeted DR message',
        body: 'For the selected DR.',
        status: PostStatus.approved,
        createdAt: DateTime(2026, 12, 15),
      ),
      CampusPostModel(
        id: 'other-target',
        authorId: 'sc-user',
        authorRole: 'Council Member',
        audience: CampusPostAudience.specificDr,
        audienceTargetIds: const ['another-dr'],
        kind: PostKind.notice,
        title: 'Other DR message',
        body: 'Not for this DR.',
        status: PostStatus.approved,
        createdAt: DateTime(2026, 12, 15),
      ),
      CampusPostModel(
        id: 'all-dr',
        authorId: 'sc-user',
        authorRole: 'Council Member',
        audience: CampusPostAudience.departmentCouncil,
        kind: PostKind.notice,
        title: 'All DR message',
        body: 'For all DRs and ADRs.',
        status: PostStatus.approved,
        createdAt: DateTime(2026, 12, 15),
      ),
    ];
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(devModeProvider.notifier).loginAsDev();
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.dr);
    container.read(devCampusPostOverridesProvider.notifier).state = posts;

    final dashboardMessages =
        await container.read(drCouncilMessagesProvider.future);
    expect(dashboardMessages.map((post) => post.id), ['targeted', 'all-dr']);

    container.read(studentViewModeProvider.notifier).state = true;
    final studentMessages =
        await container.read(drCouncilMessagesProvider.future);
    expect(studentMessages, isEmpty);
  });

  testWidgets('specific and all-DR Council posts are highlighted',
      (tester) async {
    final posts = [
      CampusPostModel(
        id: 'targeted',
        authorId: 'sc-user',
        authorRole: 'Council Member',
        audience: CampusPostAudience.specificDr,
        audienceTargetIds: const ['dev-user-001'],
        kind: PostKind.notice,
        title: 'Targeted DR message',
        body: 'For selected DRs and ADRs.',
        status: PostStatus.approved,
        createdAt: DateTime(2026, 12, 15),
      ),
      CampusPostModel(
        id: 'all-dr',
        authorId: 'sc-user',
        authorRole: 'Council Member',
        audience: CampusPostAudience.departmentCouncil,
        kind: PostKind.notice,
        title: 'All DR message',
        body: 'For all DRs and ADRs.',
        status: PostStatus.approved,
        createdAt: DateTime(2026, 12, 15),
      ),
    ];
    final container = ProviderContainer(
      overrides: [
        drCouncilMessagesProvider.overrideWith(
          (ref) => Stream.value(posts),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(devModeProvider.notifier).loginAsDev();
    container.read(devRoleProvider.notifier).setRole(DevPreviewRole.dr);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: DrCouncilMessagesTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Targeted DR message'), findsOneWidget);
    expect(find.text('All DR message'), findsOneWidget);
    expect(find.text('COUNCIL MESSAGE'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
