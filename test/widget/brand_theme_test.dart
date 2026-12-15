import 'package:college_buddy/core/constants/campus_accent.dart';
import 'package:college_buddy/core/constants/app_colors.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/core/widgets/app_logo.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
    test('Brand text contrast on page and cards, dark=$dark', () {
      expect(theme.scaffoldBackgroundColor,
          dark ? const Color(0xFF0E0E10) : const Color(0xfffaf9f6));
      expect(theme.colorScheme.surface,
          dark ? const Color(0xFF19191C) : Colors.white);
      expect(AppColors.bannerGold(theme.brightness),
          dark ? const Color(0xFFD6B36A) : const Color(0xFFECC476));
      for (final bg in [
        theme.scaffoldBackgroundColor,
        theme.colorScheme.surface
      ]) {
        for (final fg in [
          theme.colorScheme.onSurface,
          theme.colorScheme.onSurfaceVariant,
          AppColors.accentInk(theme.brightness)
        ]) {
          final a = bg.computeLuminance() + .05,
              b = fg.computeLuminance() + .05;
          expect(a > b ? a / b : b / a, greaterThanOrEqualTo(4.5));
        }
      }
    });
    test('Badge contrast on tinted cards, dark=$dark', () {
      for (final accent in CampusAccent.values) {
        final ink = accent.ink(theme.brightness);
        final fill = Color.alphaBlend(
            ink.withValues(alpha: dark ? .16 : .10), theme.colorScheme.surface);
        final a = ink.computeLuminance() + .05,
            b = fill.computeLuminance() + .05;
        expect(a > b ? a / b : b / a, greaterThanOrEqualTo(4.5),
            reason: accent.name);
      }
      expect(CampusAccent.forRole('CR'), CampusAccent.academic);
      expect(CampusAccent.forRole('Council Member'), CampusAccent.council);
      expect(
          CampusAccent.forRole('T&P Representative'), CampusAccent.placement);
    });
    testWidgets('Campus artwork and logo follow the theme, dark=$dark',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: const Scaffold(
              body: Column(children: [
            AppLogo(width: 100),
            CampusBanner(
                facade: true,
                child: SizedBox(width: double.infinity, height: 120)),
            CampusHeader(
                icon: Icons.groups,
                title: 'Campus clubs',
                subtitle: 'Student directory')
          ]))));
      final asset =
          tester.widget<Image>(find.byType(Image)).image as AssetImage;
      expect(asset.assetName,
          dark ? 'assets/images/logodark.png' : 'assets/images/logo.png');
      expect(find.byType(CampusBanner), findsOneWidget);
      final panel = tester.widget<Container>(find
          .descendant(
              of: find.byType(CampusBanner), matching: find.byType(Container))
          .first);
      final gradient = (panel.decoration as BoxDecoration).gradient!;
      expect(gradient.colors.first,
          dark ? const Color(0xFF242426) : const Color(0xff171415));
    });
  }
}
