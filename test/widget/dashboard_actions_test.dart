import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/profile/presentation/screens/profile_screen.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dashboard_actions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _Profiles extends Mock implements ProfileRepository {}

void main() {
  for (final hasProfile in [true, false]) {
    testWidgets(
        'Dashboard opens notifications and sign-out from Profile (profile available: $hasProfile)',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            builder: (_, __) => Scaffold(
                appBar: AppBar(
                    title: const Text('Dashboard'),
                    actions: const [DashboardActions()]))),
        GoRoute(
            path: AppRoutes.profileView,
            builder: (_, __) => const ProfileScreen()),
        GoRoute(
            path: AppRoutes.notifications,
            builder: (_, __) => const Scaffold(body: Text('Inbox'))),
        GoRoute(
            path: AppRoutes.mainPage,
            builder: (_, __) => const Scaffold(body: Text('Campus'))),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
          overrides: [
            devModeProvider
                .overrideWith((_) => DevModeNotifier()..loginAsDev()),
            currentProfileProvider.overrideWith((_) =>
                CurrentProfileNotifier(_Profiles(), null, isDev: hasProfile)),
            unreadNotificationsCountProvider.overrideWithValue(3),
          ],
          child: MaterialApp.router(
              theme: hasProfile ? AppTheme.lightTheme : AppTheme.darkTheme,
              routerConfig: router)));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Sign Out'), findsNothing);
      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Inbox'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('My Profile'));
      await tester.pumpAndSettle();
      final signOut =
          hasProfile ? find.text('Sign Out') : find.byTooltip('Sign Out');
      await tester.ensureVisible(signOut);
      await tester.pumpAndSettle();
      await tester.tap(signOut);
      await tester.pumpAndSettle();
      expect(find.text('Confirm Sign Out'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Student View'));
      await tester.pumpAndSettle();
      expect(find.text('Campus'), findsOneWidget);
    });
  }
}
