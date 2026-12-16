import 'package:college_buddy/features/about/team_credits.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/core/widgets/acm_credit.dart';
import 'package:college_buddy/core/widgets/logo_reveal.dart';
import 'package:college_buddy/features/about/about_screen.dart';
import 'package:college_buddy/features/auth/presentation/screens/login_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/shell/presentation/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Client extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

void main() {
  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    testWidgets('ACM credits and offline pages in ${theme.brightness}',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = _Client();
      final auth = _Auth();
      when(() => client.auth).thenReturn(auth);
      when(() => auth.currentUser).thenReturn(null);
      when(() => auth.onAuthStateChange)
          .thenAnswer((_) => const Stream<AuthState>.empty());
      Future<void> show(Widget page) async {
        await tester.pumpWidget(ProviderScope(
          key: UniqueKey(),
          overrides: [
            teamCreditsProvider.overrideWith((_) async => [
                  for (final name in [
                    'AnkurKumarIO',
                    'Clive',
                    'OmSwapnilGade',
                    'catriatbus'
                  ])
                    TeamCredit(name: name, section: CreditSection.contributors),
                ]),
            supabaseClientProvider.overrideWithValue(client),
            installedVersionProvider.overrideWith((_) async => '1.0.15'),
            currentUserRolesProvider.overrideWith(
                (_) => Stream.value(const UserRolesState.empty())),
          ],
          child: MaterialApp(
              debugShowCheckedModeBanner: false, theme: theme, home: page),
        ));
        await tester.pumpAndSettle();
      }

      Future<void> open(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await show(const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: LogoLaunchScreen()));
      expect(find.text('ACM VNIT'), findsOneWidget);
      await show(const LoginScreen());
      for (final feature in [
        'Academics',
        'Campus feed',
        'Clubs',
        'Attendance'
      ]) {
        expect(find.text(feature), findsOneWidget);
      }
      for (final link in {
        'Privacy': 'Privacy Information',
        'Help & support': 'Help & Support'
      }.entries) {
        await open(find.text(link.key));
        expect(find.text(link.value), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await open(find.byType(AcmCredit));
      expect(find.text('Version 1.0.15'), findsOneWidget);
      expect(find.text('Version History'), findsNothing);
      await open(find.text('Development Team'));
      for (final name in [
        'AnkurKumarIO',
        'Clive',
        'OmSwapnilGade',
        'catriatbus'
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (final entry in {
        'Help & Support': 'Signing in',
        'Privacy Information': 'Shared devices'
      }.entries) {
        await open(find.text(entry.key));
        expect(find.text(entry.value), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(AcmCredit), findsOneWidget);
      await show(const SettingsScreen());
      await tester.scrollUntilVisible(find.text('About College Buddy'), 200,
          scrollable: find.byType(Scrollable).first);
      await open(find.text('About College Buddy'));
      expect(find.byType(AboutScreen), findsOneWidget);
    });
  }
}
