import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/presentation/screens/manage_club_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

void main() {
  Future<void> pumpScreen(
    WidgetTester tester, {
    required DevPreviewRole devRole,
    bool studentView = false,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
            (ref) => DevRoleNotifier()..setRole(devRole),
          ),
          studentViewModeProvider.overrideWith((ref) => studentView),
        ],
        child: const MaterialApp(home: ManageClubScreen(clubId: 'club-acm')),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Club head sees the roster and Add Member action', (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.clubHead);

    expect(find.text('Manage ACM Student Chapter'), findsOneWidget);
    expect(find.text('Add Member'), findsOneWidget);
    // Seeded dev roster
    expect(find.text('Arjun Mehta'), findsOneWidget);
    expect(find.text('Core Member'), findsAtLeast(1));
  });

  testWidgets('Plain student is blocked from managing', (tester) async {
    await pumpScreen(tester, devRole: DevPreviewRole.student);

    expect(
      find.text(
        'Only the club head (or a delegated core member) can manage this club.',
      ),
      findsOneWidget,
    );
    expect(find.text('Add Member'), findsNothing);
  });

  testWidgets('Student View mode hides club powers from the head',
      (tester) async {
    await pumpScreen(
      tester,
      devRole: DevPreviewRole.clubHead,
      studentView: true,
    );

    expect(
      find.text(
        'Only the club head (or a delegated core member) can manage this club.',
      ),
      findsOneWidget,
    );
  });
}
