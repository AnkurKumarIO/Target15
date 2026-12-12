import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/presentation/screens/clubs_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

// Minimal shell replica — same logic the real AppShell uses.
class _TestShell extends ConsumerWidget {
  const _TestShell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isClubHeadView = ref.watch(clubHeadViewModeProvider);
    return Scaffold(
      body: const ClubsScreen(),
      bottomNavigationBar: isClubHeadView
          ? null // No nav bar in Club Head view — Clubs is the only destination.
          : NavigationBar(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups),
                  label: 'Clubs',
                ),
                NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book),
                  label: 'Academics',
                ),
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.find_in_page_outlined),
                  selectedIcon: Icon(Icons.find_in_page),
                  label: 'Lost & Found',
                ),
                NavigationDestination(
                  icon: Icon(Icons.sports_basketball_outlined),
                  selectedIcon: Icon(Icons.sports_basketball),
                  label: 'Sports',
                ),
              ],
            ),
    );
  }
}

Widget _buildApp({required bool isClubHead}) {
  return ProviderScope(
    overrides: [
      devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
      devRoleProvider.overrideWith(
        (ref) => DevRoleNotifier()
          ..setRole(
              isClubHead ? DevPreviewRole.clubHead : DevPreviewRole.student),
      ),
      studentViewModeProvider.overrideWith((ref) => false),
      clubHeadViewModeProvider.overrideWith((ref) => isClubHead),
    ],
    child: const MaterialApp(home: _TestShell()),
  );
}

void main() {
  testWidgets('Club Head view shows no nav bar (Clubs is the only dest)',
      (tester) async {
    await tester.pumpWidget(_buildApp(isClubHead: true));
    await tester.pumpAndSettle();

    // No NavigationBar at all in club head view.
    expect(find.byType(NavigationBar), findsNothing);
    // Clubs screen content is still visible.
    expect(find.byType(ClubsScreen), findsOneWidget);
    // Other tab labels don't appear.
    expect(find.text('Academics'), findsNothing);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Lost & Found'), findsNothing);
    expect(find.text('Sports'), findsNothing);
  });

  testWidgets('Student view shows all 5 tabs', (tester) async {
    await tester.pumpWidget(_buildApp(isClubHead: false));
    await tester.pumpAndSettle();

    expect(find.text('Clubs'), findsOneWidget);
    expect(find.text('Academics'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Lost & Found'), findsOneWidget);
    expect(find.text('Sports'), findsOneWidget);
  });

  testWidgets('Switching from Club Head to Student view restores all tabs',
      (tester) async {
    final container = ProviderContainer(overrides: [
      devModeProvider.overrideWith((ref) => DevModeNotifier()..loginAsDev()),
      devRoleProvider.overrideWith(
        (ref) => DevRoleNotifier()..setRole(DevPreviewRole.clubHead),
      ),
      studentViewModeProvider.overrideWith((ref) => false),
      clubHeadViewModeProvider.overrideWith((ref) => true),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: _TestShell()),
    ));
    await tester.pumpAndSettle();

    // Club head mode: no NavigationBar.
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Academics'), findsNothing);

    // Switch to student view.
    container.read(clubHeadViewModeProvider.notifier).state = false;
    container.read(studentViewModeProvider.notifier).state = true;
    await tester.pumpAndSettle();

    // All 5 tabs visible.
    expect(find.text('Academics'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
  });
}
