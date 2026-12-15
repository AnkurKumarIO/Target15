import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:college_buddy/features/council/data/council_providers.dart';
import 'package:college_buddy/features/council/presentation/screens/council_overview_tab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final admin in [false, true]) {
    testWidgets('Overview routes to the right dashboard tab (admin=$admin)',
        (tester) async {
      final tabs = TabController(length: 5, vsync: tester);
      addTearDown(tabs.dispose);
      final controller = admin ? null : tabs;
      await tester.pumpWidget(ProviderScope(
          overrides: [
            overviewStatsProvider.overrideWith((ref) async => {
                  'totalStudents': 100,
                  'pendingApprovals': 4,
                  'deptsMissingDr': 1,
                  'clubsMissingHead': 2
                }),
            allClassesSummaryProvider.overrideWith((ref) async => [])
          ],
          child: MaterialApp(
              theme: admin ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: DefaultTabController(
                  length: 5,
                  child: Scaffold(
                      appBar: AppBar(
                          bottom: CampusTabs(
                              scrollable: true,
                              controller: controller,
                              tabs: const [
                            Text('Overview'),
                            Text('Main Feed'),
                            Text('Approvals'),
                            Text('Departments'),
                            Text('Clubs')
                          ])),
                      body: TabBarView(controller: controller, children: [
                        CouncilOverviewTab(onSwitchTab: controller?.animateTo),
                        const Text('Published posts'),
                        const Text('Review queue'),
                        const Text('Department directory'),
                        const Text('Club directory')
                      ]))))));
      await tester.pumpAndSettle();
      for (final pair in [
        ('Pending approvals', 'Review queue'),
        ('Missing DR', 'Department directory'),
        ('Missing club head', 'Club directory')
      ]) {
        await tester.tap(find.text(pair.$1));
        await tester.pumpAndSettle();
        expect(find.text(pair.$2), findsOneWidget);
        await tester.tap(find.text('Overview'));
        await tester.pumpAndSettle();
      }
    });
  }
}
