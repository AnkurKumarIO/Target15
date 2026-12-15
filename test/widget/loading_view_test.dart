import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('Loading logo stays centered inside the ring (dark=$dark)',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: const Scaffold(body: LoadingView(size: 208)),
      ));
      final logo = find.byType(Image);
      final ring = find.byType(CircularProgressIndicator);
      final asset = tester.widget<Image>(logo).image as AssetImage;
      expect(asset.assetName,
          dark ? 'assets/images/logodark.png' : 'assets/images/logo.png');
      expect(tester.getSize(ring), const Size.square(208));
      expect(tester.getSize(logo).width, greaterThan(150));
      expect(tester.widget<CircularProgressIndicator>(ring).value, isNull);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getCenter(logo), tester.getCenter(ring));
    });
  }

  testWidgets('Loader fits a short panel with a message', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
          body: SizedBox(
              height: 80, child: LoadingView(message: 'Fetching posts'))),
    ));
    expect(find.text('Fetching posts'), findsOneWidget);
    expect(tester.getRect(find.byType(CircularProgressIndicator)).bottom,
        lessThan(80));
    expect(tester.takeException(), isNull);
  });
}
