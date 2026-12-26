import 'package:college_buddy/features/admin/data/admin_providers.dart';
import 'package:college_buddy/features/admin/data/admin_repository.dart';
import 'package:college_buddy/features/admin/presentation/screens/admin_settings_tab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
      'Admin settings reveal controls only in their respective sections',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(340, 730));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var loads = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        adminReleasesProvider.overrideWith((ref) async {
          loads++;
          return [
            AppReleaseSummary(
                id: 'one',
                versionName: '1.0.47',
                versionCode: 58,
                apkUrl: 'https://example.org/app.apk',
                releaseNotes: 'Bug fixes',
                createdAt: DateTime(2026, 12, 26)),
          ];
        }),
      ],
      child: const MaterialApp(home: Scaffold(body: AdminSettingsTab())),
    ));
    await tester.pumpAndSettle();
    final rollover = find.textContaining('Year Rollover —');
    expect(rollover, findsNothing);
    expect(find.text('Publish'), findsNothing);
    expect(find.text('Allowed Email Domain'), findsNothing);
    expect(loads, 0);

    Future<void> toggle(String title) async {
      await tester.ensureVisible(find.text(title));
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
    }

    await toggle('Platform');
    expect(find.text('Allowed Email Domain'), findsOneWidget);
    expect(loads, 0);
    await toggle('Platform');
    await toggle('App Releases (Android)');
    expect(loads, 1);
    expect(find.text('v1.0.47'), findsOneWidget);
    expect(find.byTooltip('Delete release'), findsOneWidget);
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();
    expect(find.text('Publish New Release'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await toggle('App Releases (Android)');
    expect(find.text('Publish'), findsNothing);
    await toggle('Danger Zone');
    expect(rollover, findsOneWidget);
    await tester.tap(rollover);
    await tester.pumpAndSettle();
    expect(find.text('Year Rollover'), findsOneWidget);
  });
}
