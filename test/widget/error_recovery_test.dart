import 'dart:async';
import 'dart:convert';
import 'package:college_buddy/features/communities/data/academic_cache.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/recovery_layer.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/auth/presentation/auth_controller.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets(
      'offline role failure shows only own notices and recovers on reconnect',
      (tester) async {
    final offline = ValueNotifier(true);
    addTearDown(offline.dispose);
    String snapshot(String owner) => jsonEncode({
          'owner': owner,
          'scope': 'cse',
          'saved': DateTime.now().toIso8601String(),
          'items': [
            {'title': 'Notice for $owner', 'body': 'Class at nine'}
          ]
        });
    FlutterSecureStorage.setMockInitialValues({
      AcademicCache.key('class'): snapshot(devUser.id),
      AcademicCache.key('tnp'): snapshot('other'),
    });
    var calls = 0;
    await tester.pumpWidget(ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(devUser),
          authStateChangesProvider.overrideWith((ref) => const Stream.empty()),
          currentUserRolesProvider.overrideWith((ref) => calls++ == 0
              ? Stream.error(http.ClientException('offline'))
              : Stream.value(const UserRolesState.empty())),
        ],
        child: MaterialApp(
            home: RecoveryLayer(
                disconnected: offline, child: const SizedBox()))));
    await tester.pumpAndSettle();
    expect(find.text('Saved notices'), findsOneWidget);
    expect(find.text('Class at nine'), findsOneWidget);
    expect(find.text('Notice for other'), findsNothing);
    expect(find.text('Unable to load your roles'), findsNothing);
    offline.value = false;
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Saved notices'), findsNothing);
  });
  for (final brightness in Brightness.values) {
    testWidgets('recovery preserves drafts and handles sign-out in $brightness',
        (tester) async {
      final auth = StreamController<AuthState>();
      final offline = ValueNotifier(false);
      var attempts = 0;
      final container = ProviderContainer(overrides: [
        currentUserProvider.overrideWithValue(devUser),
        authStateChangesProvider.overrideWith((ref) => auth.stream),
        currentUserRolesProvider.overrideWith((ref) => attempts++ == 0
            ? Stream.error(const PostgrestException(message: 'private-detail'))
            : Stream.value(const UserRolesState.empty())),
      ]);
      addTearDown(auth.close);
      addTearDown(offline.dispose);
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: RecoveryLayer(
                  disconnected: offline,
                  child: const Scaffold(body: TextField())))));
      await tester.pumpAndSettle();
      expect(find.textContaining('private-detail'), findsNothing);
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('Try Again'), findsNothing);
      await tester.enterText(find.byType(TextField), 'draft');
      offline.value = true;
      await tester.pump();
      expect(find.textContaining('Connection interrupted'), findsOneWidget);
      offline.value = false;
      await tester.pump();
      expect(find.text('draft'), findsOneWidget);
      for (final manual in [true, false]) {
        auth.add(AuthState(AuthChangeEvent.signedIn,
            Session(accessToken: 'fake', tokenType: 'bearer', user: devUser)));
        await tester.pumpAndSettle();
        if (manual) {
          container.read(signOutRequestedProvider.notifier).state = true;
        }
        auth.add(const AuthState(AuthChangeEvent.signedOut, null));
        await tester.pumpAndSettle();
        expect(find.text('Session expired'),
            manual ? findsNothing : findsOneWidget);
      }
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Session expired'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
