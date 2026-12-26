import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_repository.dart';
import 'package:college_buddy/features/communities/domain/club_model.dart';
import 'package:college_buddy/features/communities/presentation/screens/clubs_screen.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

class _UnsortedClubsRepo implements CommunitiesRepository {
  @override
  Future<List<ClubModel>> getClubs() async => const [
        ClubModel(id: 'c1', name: 'Octaves', status: 'active'),
        ClubModel(id: 'c2', name: 'e-Cell', status: 'active'),
        ClubModel(id: 'c3', name: 'ACM', status: 'active'),
        ClubModel(id: 'c4', name: 'IvLabs', status: 'active'),
      ];

  @override
  Future<Set<String>> getFollowedClubIds() async => const {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Club head sees the Manage shortcut on their club card only',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devModeProvider
              .overrideWith((ref) => DevModeNotifier()..loginAsDev()),
          devRoleProvider.overrideWith(
            (ref) => DevRoleNotifier()..setRole(DevPreviewRole.clubHead),
          ),
          studentViewModeProvider.overrideWith((ref) => false),
        ],
        child: const MaterialApp(home: ClubsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Exactly one club is led by the dev head (Club A).
    expect(find.text('Your club — Manage'), findsOneWidget);
    expect(find.text('Club A'), findsOneWidget);
  });

  testWidgets('Plain student sees no Manage shortcut', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devModeProvider
              .overrideWith((ref) => DevModeNotifier()..loginAsDev()),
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

  testWidgets(
      'ClubsScreen lists clubs in alphabetical order (case-insensitive)',
      (tester) async {
    // Lay out all four cards together to compare their positions.
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        devModeProvider.overrideWith((ref) => DevModeNotifier()),
        currentUserProvider.overrideWith((ref) => null),
        unreadClubIdsProvider.overrideWith((ref) => const {}),
        communitiesRepositoryProvider.overrideWithValue(_UnsortedClubsRepo()),
        effectiveUserRolesProvider.overrideWith(
          (ref) => const AsyncValue.data(UserRolesState.empty()),
        ),
        studentViewModeProvider.overrideWith((ref) => false),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ClubsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final acmTop = tester.getTopLeft(find.text('ACM')).dy;
    final eCellTop = tester.getTopLeft(find.text('e-Cell')).dy;
    final ivLabsTop = tester.getTopLeft(find.text('IvLabs')).dy;
    final octavesTop = tester.getTopLeft(find.text('Octaves')).dy;

    expect(acmTop, lessThan(eCellTop));
    expect(eCellTop, lessThan(ivLabsTop));
    expect(ivLabsTop, lessThan(octavesTop));
  });
}
