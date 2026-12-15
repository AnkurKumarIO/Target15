import 'dart:async';

import 'package:college_buddy/features/shell/presentation/widgets/permission_prompt.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  final notifications = Permission.notification.value;
  final updates = Permission.requestInstallPackages.value;
  final statuses = <int, int>{};
  final requests = <int>[];
  int allowed = 0;
  bool openedSettings = false;

  setUp(() {
    statuses.clear();
    requests.clear();
    allowed = 0;
    openedSettings = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'checkPermissionStatus':
          return statuses[call.arguments] ?? 0;
        case 'requestPermissions':
          final id = (call.arguments as List).single as int;
          requests.add(id);
          statuses[id] = 1;
          return {id: 1};
        case 'openAppSettings':
          openedSettings = true;
          return true;
        default:
          throw UnsupportedError(call.method);
      }
    });
  });

  Future<void> open(WidgetTester tester, {int sdk = 35}) async {
    if (find.byType(Navigator).evaluate().isEmpty) {
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    }
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(PermissionPrompt.checkAndPrompt(nav.overlay!.context,
        sdk: sdk, onNotificationsAllowed: () => allowed++));
    await tester.pumpAndSettle();
  }

  testWidgets('Only missing permissions return after skipping', (tester) async {
    await open(tester);
    expect(find.text('Allow'), findsNWidgets(2));
    await tester.tap(find.text('Allow').first);
    await tester.pumpAndSettle();
    expect(allowed, 1);
    expect(find.text('Phone notifications'), findsNothing);
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();
    await open(tester);
    expect(find.text('Allow'), findsOneWidget);
    expect(find.text('Install app updates'), findsOneWidget);
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(requests, [notifications, updates]);
    expect(find.text('Quick Setup'), findsNothing);
    await open(tester);
    expect(find.text('Quick Setup'), findsNothing);
    expect(allowed, 1);
  });

  testWidgets('Blocked notifications go to Settings and refresh on resume',
      (tester) async {
    statuses[updates] = 1;
    statuses[notifications] = PermissionStatus.permanentlyDenied.index;
    await open(tester);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(openedSettings, isTrue);
    expect(requests, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    statuses[notifications] = 1;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Quick Setup'), findsNothing);
    expect(allowed, 1);
  });

  testWidgets('No per-app installer prompt below Android 8', (tester) async {
    statuses[notifications] = 1;
    await open(tester, sdk: 25);
    expect(find.text('Quick Setup'), findsNothing);
  });
}
