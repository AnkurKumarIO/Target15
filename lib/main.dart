import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/widgets/logo_reveal.dart';
import 'core/widgets/recovery_layer.dart';
import 'core/env/app_env.dart';
import 'core/router/app_router.dart';
import 'core/supabase/supabase_client.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/android_auth_links.dart';
import 'features/notifications/presentation/push_coordinator.dart';
import 'core/theme/theme_provider.dart';
import 'features/attendance/data/attendance_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'Plus Jakarta Sans']) {
      final slug = font.toLowerCase().replaceAll(' ', '');
      yield LicenseEntryWithLineBreaks(
          [font], await rootBundle.loadString('assets/fonts/$slug-OFL.txt'));
    }
  });

  runApp(FutureBuilder<_Startup>(
    future: _initialize(),
    builder: (context, snapshot) {
      final prefs = snapshot.data?.prefs;
      return LogoIntro(
        destination: prefs == null
            ? null
            : ProviderScope(
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(prefs),
                  themeModeProvider.overrideWith(
                    (ref) =>
                        ThemeModeNotifier(ThemeModeNotifier.load(prefs), prefs),
                  ),
                ],
                child:
                    CollegeBuddyApp(disconnected: snapshot.data!.disconnected),
              ),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode:
              prefs == null ? ThemeMode.system : ThemeModeNotifier.load(prefs),
          home: snapshot.hasError
              ? const Scaffold(
                  body: Center(
                      child: Text(
                          'Unable to start College Buddy. Please restart the app.')))
              : const LogoLaunchScreen(),
        ),
      );
    },
  ));
}

typedef _Startup = ({
  SharedPreferences prefs,
  ValueListenable<bool> disconnected
});

Future<_Startup> _initialize() async {
  await AppEnv.init();

  // Initialize Supabase Flutter Client
  final disconnected = await initSupabase();
  return (
    prefs: await SharedPreferences.getInstance(),
    disconnected: disconnected
  );
}

class CollegeBuddyApp extends ConsumerWidget {
  const CollegeBuddyApp({super.key, required this.disconnected});
  final ValueListenable<bool> disconnected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return PushCoordinator(
        router: router,
        child: MaterialApp.router(
          title: 'College Buddy',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          routerConfig: router,
          builder: (context, child) => RecoveryLayer(
              disconnected: disconnected,
              child: handlesAndroidAuthLinks
                  ? AndroidAuthLinks(router: router, child: child!)
                  : child!),
        ));
  }
}
