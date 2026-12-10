import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/presentation/screens/club_detail_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

void main() {
  Widget buildApp(DevPreviewRole role) {
    return ProviderScope(
      overrides: [
        devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
        devRoleProvider.overrideWith(
          (ref) => DevRoleNotifier()..setRole(role),
        ),
        studentViewModeProvider.overrideWith((ref) => false),
      ],
      child: const MaterialApp(home: ClubDetailScreen(clubId: 'club-acm')),
    );
  }

  testWidgets('Club head sees the Manage button on their club',
      (tester) async {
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
  });
}
