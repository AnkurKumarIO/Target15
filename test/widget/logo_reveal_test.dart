import 'package:college_buddy/core/widgets/logo_reveal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget launch({bool ready = false}) => LogoIntro(
      destination: ready ? const SizedBox(key: ValueKey('router')) : null,
      child: const MaterialApp(home: LogoLaunchScreen()));

  testWidgets('fast startup waits for the entire reveal', (tester) async {
    await tester.pumpWidget(launch());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(launch(ready: true));
    await tester.pump(const Duration(milliseconds: 2099));
    expect(find.byType(LogoLaunchScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('router')), findsNothing);
    // Advance one display frame past the end of the timeline.
    await tester.pump(const Duration(milliseconds: 17));
    expect(find.byType(LogoLaunchScreen), findsNothing);
    expect(find.byKey(const ValueKey('router')), findsOneWidget);
  });

  testWidgets('slow startup holds the finished logo until ready',
      (tester) async {
    await tester.pumpWidget(launch());
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.text('College Buddy'), findsOneWidget);
    expect(find.byType(RotationTransition), findsWidgets);
    await tester.pumpWidget(launch(ready: true));
    expect(find.byKey(const ValueKey('router')), findsOneWidget);
  });

  testWidgets('reduced motion displays the finished artwork and static ring',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: LogoLaunchScreen())));
    await tester.pumpAndSettle();
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.text('College Buddy'), findsOneWidget);
    expect(
        tester
            .widget<CircularProgressIndicator>(
                find.byType(CircularProgressIndicator))
            .value,
        1);
  });
}
