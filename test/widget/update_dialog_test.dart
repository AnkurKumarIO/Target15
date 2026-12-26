import 'dart:async';
import 'package:college_buddy/features/update/data/app_update_service.dart';
import 'package:college_buddy/features/update/domain/app_release_model.dart';
import 'package:college_buddy/features/update/presentation/update_checker.dart';
import 'package:college_buddy/features/update/presentation/update_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _Download extends AppUpdateService {
  final done = Completer<void>();
  @override
  Future<void> downloadAndInstall(AppReleaseModel release,
      {required void Function(int, int) onProgress}) {
    onProgress(12000000, 24000000);
    return done.future;
  }
}

void main() {
  test('APK downloads must belong to the official release repository', () {
    const url = 'https://github.com/AnkurKumarIO/Target15/releases/download/'
        'v1.0.40%2B51/college-buddy-arm64-v8a.apk';
    bool accepts(String value) => AppUpdateService.isOfficialApk(Uri.parse(value));
    expect(accepts(url), isTrue);
    expect(accepts(url.replaceAll('%2B', '+')), isTrue);
    expect(accepts(url.replaceFirst('https:', 'http:')), isFalse);
    expect(accepts(url.replaceFirst('github.com', 'github.com.invalid')), isFalse);
    expect(accepts(url.replaceFirst('Target15', 'Other')), isFalse);
    expect(accepts(url.replaceFirst('arm64-v8a', 'other')), isFalse);
  });

  test('split APKs compare the base build and keep the installed ABI', () {
    AppReleaseModel? check(int code, int latest,
            {bool universalOnly = false}) =>
        AppUpdateService.availableRelease({
          'tag_name': 'v1.0.31+$latest',
          'assets': [
            for (final name in [
              'latest',
              if (!universalOnly) ...['arm64-v8a', 'armeabi-v7a', 'x86_64']
            ])
              {'name': 'college-buddy-$name.apk', 'browser_download_url': name},
          ],
        },
            installedVersion: '1.0.30',
            installedCode: code,
            baseCode: 41,
            deviceAbi: 'arm64-v8a');
    for (final pair in {
      41: 'arm64-v8a',
      1041: 'armeabi-v7a',
      2041: 'arm64-v8a',
      4041: 'x86_64'
    }.entries) {
      expect(check(pair.key, 42)?.apkUrl, pair.value);
      expect(check(pair.key, 41), isNull);
      expect(check(pair.key, 40), isNull);
    }
    expect(check(2041, 42, universalOnly: true), isNull);
    expect(check(41, 42, universalOnly: true)?.apkUrl, 'latest');
  });
  AppReleaseModel release(String body) => AppReleaseModel.fromGitHub({
        'tag_name': 'v1.0.4+15',
        'body': body,
        'published_at': '2026-12-14T12:00:00Z',
        'assets': [
          {'name': 'college-buddy-latest.apk', 'size': 24000000}
        ],
      }, installedVersion: '1.0.3');

  test('legacy build notes stay hidden and required flag is retained', () {
    final update = release(
        'Built from commit abcdef123.\nDownload college-buddy-latest.apk\n1. Open it.\n- commit abcdef123\n- https://example.com\nmandatory: true');
    expect(update.releaseNotes, isEmpty);
    expect(update.isMandatory, isTrue);
    expect(update.versionCode, 15);
    expect(update.versionName, '1.0.4');
  });

  testWidgets('required update cannot be postponed', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home:
            Scaffold(body: UpdateDialog(release: release('mandatory: true')))));
    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
    expect(find.text('Release highlights'), findsNothing);
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
  });

  testWidgets('optional update shows notes, progress and safe retry',
      (tester) async {
    final service = _Download();
    await tester.pumpWidget(ProviderScope(
        overrides: [appUpdateServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
                body: UpdateDialog(
                    release: release('- \u{1F514} New launch screen.'))))));
    expect(find.text('New launch screen.'), findsOneWidget);
    expect(find.text('Installed version 1.0.3'), findsOneWidget);
    expect(find.textContaining('24.0 MB'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);
    await tester.ensureVisible(find.text('Update now'));
    await tester.tap(find.text('Update now'));
    await tester.pump();
    expect(find.textContaining('12.0 MB of 24.0 MB'), findsOneWidget);
    expect(find.textContaining('50%'), findsOneWidget);
    service.done.completeError(Exception('HTTP 404'));
    await tester.pump();
    expect(find.textContaining('HTTP'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets(
      'UpdateChecker prompts from MaterialApp.router builder before sign-in',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(
          path: '/login',
          builder: (_, __) => const Scaffold(body: Text('Sign in')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pendingUpdateProvider.overrideWith(
            (ref) async => release('- Faster startup.'),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => UpdateChecker(
            navigatorKey: router.routerDelegate.navigatorKey,
            child: child!,
          ),
        ),
      ),
    );
    // UpdateChecker waits for the initial router/auth redirect to settle
    // before presenting the modal, matching the production startup flow.
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byType(UpdateDialog), findsOneWidget);
    expect(find.text('Faster startup.'), findsOneWidget);
  });
  testWidgets('offline startup checks on reconnect and prompts only once',
      (tester) async {
    final offline = ValueNotifier(true);
    addTearDown(offline.dispose);
    var calls = 0;
    await tester.pumpWidget(ProviderScope(
        overrides: [
          pendingUpdateProvider.overrideWith((ref) async {
            calls++;
            return release('- New build.');
          }),
        ],
        child: MaterialApp(
            home: UpdateChecker(
                disconnected: offline, child: const Scaffold()))));
    await tester.pump(const Duration(milliseconds: 1200));
    expect(calls, 0);
    offline.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(UpdateDialog), findsOneWidget);
    offline.value = true;
    offline.value = false;
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

}
