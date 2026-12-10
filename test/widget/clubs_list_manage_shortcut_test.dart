import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/presentation/screens/clubs_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

void main() {
  testWidgets('Club head sees the Manage shortcut on their club card only',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
            (ref) => DevRoleNotifier()..setRole(DevPreviewRole.clubHead),
          ),
          studentViewModeProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: ClubsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Exactly one club is led by the dev head (ACM Student Chapter).
    expect(find.text('Your club — Manage'), findsOneWidget);
    expect(find.text('ACM Student Chapter'), findsOneWidget);
  });

  testWidgets('Plain student sees no Manage shortcut', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
            (ref) => DevRoleNotifier()..setRole(DevPreviewRole.student),
          ),
          studentViewModeProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: ClubsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your club — Manage'), findsNothing);
  });
}
