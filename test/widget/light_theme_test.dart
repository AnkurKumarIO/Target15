import 'package:college_buddy/core/constants/app_colors.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/core/theme/theme_provider.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/features/auth/presentation/screens/login_screen.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/shell/presentation/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  test('AppTheme.lightTheme uses light surfaces and dark foreground contrast',
      () {
    final light = AppTheme.lightTheme;
    expect(light.brightness, Brightness.light);
    expect(light.scaffoldBackgroundColor, AppColors.backgroundLight);
    expect(light.colorScheme.surface, AppColors.surfaceLight);
    expect(light.colorScheme.onSurface, AppColors.textPrimaryLight);
    expect(light.colorScheme.primary, isNot(light.colorScheme.onPrimary));
    expect(light.scaffoldBackgroundColor.computeLuminance(), greaterThan(0.5));
    expect(light.colorScheme.surface.computeLuminance(), greaterThan(0.5));
    expect(light.colorScheme.onSurface.computeLuminance(), lessThan(0.2));
  });

  testWidgets(
      'AppButton primary variant uses onPrimary contrast in light & dark themes',
      (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: AppButton(label: 'Continue', onPressed: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(find.text('Continue'));
      expect(text.style?.color, theme.colorScheme.onPrimary);
      expect(text.style?.color, isNot(theme.colorScheme.primary));
    }
  });

  testWidgets('LoginScreen uses light scaffold background in light theme',
      (tester) async {
    final mockSupabase = _MockSupabaseClient();
    final mockAuth = _MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);
    when(() => mockAuth.onAuthStateChange).thenAnswer(
      (_) => const Stream<AuthState>.empty(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(
      scaffold.backgroundColor ?? AppTheme.lightTheme.scaffoldBackgroundColor,
      AppColors.backgroundLight,
    );
    expect(find.text('College Buddy'), findsOneWidget);
  });

  testWidgets('SettingsScreen switches themeModeProvider to ThemeMode.light',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserRolesProvider.overrideWith(
            (ref) => Stream.value(const UserRolesState(roles: [])),
          ),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: const SettingsScreen(),
            );
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Light Theme'));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
    expect(container.read(themeModeProvider), ThemeMode.light);

    final context = tester.element(find.byType(SettingsScreen));
    expect(Theme.of(context).brightness, Brightness.light);
    expect(
        Theme.of(context).scaffoldBackgroundColor, AppColors.backgroundLight);
  });
}
