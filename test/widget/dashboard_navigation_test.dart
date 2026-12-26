import 'package:college_buddy/features/adoption/domain/class_adoption_model.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/core/widgets/dashboard_shortcuts.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:college_buddy/features/council/data/council_providers.dart';
import 'package:college_buddy/features/council/presentation/screens/council_overview_tab.dart';
import 'package:college_buddy/features/council/presentation/widgets/institute_destination.dart';
import 'package:college_buddy/features/feedback/data/feedback_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  for (final admin in [false, true]) {
    for (final compact in [false, true]) {
      testWidgets(
          'Overview opens every destination (admin=$admin, compact=$compact)',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize =
            compact ? const Size(320, 680) : const Size(390, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final destinations = [
          InstituteDestination.overview,
          InstituteDestination.feed,
          InstituteDestination.approvals,
          InstituteDestination.departments,
          InstituteDestination.mentors,
          InstituteDestination.clubs,
          if (admin) InstituteDestination.announcements,
          InstituteDestination.members,
          if (admin) ...[
            InstituteDestination.admins,
            InstituteDestination.users,
            InstituteDestination.structure,
            InstituteDestination.settings,
          ],
          InstituteDestination.moderation,
          if (admin) ...[
            InstituteDestination.team,
            InstituteDestination.reviews,
            InstituteDestination.reports,
            InstituteDestination.health,
          ],
        ];
        final tabs = TabController(length: destinations.length, vsync: tester);
        addTearDown(tabs.dispose);
        final controller = admin ? null : tabs;
        var reportQueries = 0;
        final router = GoRouter(routes: [
          GoRoute(
              path: '/',
              builder: (context, state) => DefaultTabController(
                  length: destinations.length,
                  child: Scaffold(
                      appBar: AppBar(
                          leading: Builder(
                              builder: (context) => IconButton(
                                  icon: const Icon(Icons.home),
                                  onPressed: () => (controller ??
                                          DefaultTabController.of(context))
                                      .animateTo(0)))),
                      body: TabBarView(controller: controller, children: [
                        CouncilOverviewTab(
                            destinations: destinations,
                            onSwitchTab: controller?.animateTo),
                        for (final tab in destinations.skip(1))
                          Center(child: Text('Opened ${tab.name}')),
                      ])))),
          GoRoute(
              path: AppRoutes.councilAdoption,
              builder: (context, state) =>
                  const Scaffold(body: Text('Opened adoption'))),
        ]);
        addTearDown(router.dispose);
        await tester.pumpWidget(ProviderScope(
            overrides: [
              overviewStatsProvider.overrideWith((ref) async => {
                    'totalStudents': 100,
                    'pendingApprovals': 4,
                    'deptsMissingDr': 1,
                    'clubsMissingHead': 2,
                  }),
              allClassesSummaryProvider.overrideWith((ref) async => [
                    for (final section in ['A', 'B'])
                      ClassAdoptionSummary(
                          classId: section,
                          className: 'CSE $section',
                          departmentCode: 'CSE',
                          year: 1,
                          section: section,
                          totalRegistered: 12,
                          joinedThisWeek: 1,
                          joinedThisMonth: 2),
                  ]),
              unresolvedReportCountProvider.overrideWith((ref) async {
                reportQueries++;
                return 7;
              }),
            ],
            child: MaterialApp.router(
                routerConfig: router,
                builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                          textScaler: TextScaler.linear(compact ? 1.4 : 1)),
                      child: child!,
                    ),
                theme: admin ? AppTheme.darkTheme : AppTheme.lightTheme)));
        await tester.pumpAndSettle();
        expect(reportQueries, admin ? greaterThan(0) : equals(0));
        expect(find.text('Institute overview'), findsNothing);
        expect(find.text('VNIT Nagpur'), findsOneWidget);
        expect(find.text('100 registered profiles'), findsOneWidget);
        if (!admin) expect(find.text('Management'), findsNothing);
        for (final pair in [
          ('Pending approvals', 'approvals'),
          ('Missing DR', 'departments'),
          ('Missing club head', 'clubs'),
        ]) {
          await tester.tap(find.text(pair.$1));
          await tester.pumpAndSettle();
          expect(find.text('Opened ${pair.$2}'), findsOneWidget);
          await tester.tap(find.byIcon(Icons.home));
          await tester.pumpAndSettle();
        }
        for (final item in [
          ...destinations.skip(1),
          InstituteDestination.adoption
        ]) {
          final tile = find.byKey(ValueKey(item));
          await tester.scrollUntilVisible(tile, 250,
              scrollable: find
                  .descendant(
                      of: find.byType(ListView),
                      matching: find.byType(Scrollable))
                  .first);
          await tester.pumpAndSettle();
          if (item == InstituteDestination.adoption) {
            expect(find.text('Institute Adoption'), findsOneWidget);
            expect(find.text('CSE · 2 sections'), findsOneWidget);
            expect(find.text('24 registered'), findsOneWidget);
            expect(find.text('Full View'), findsNothing);
            expect(find.text('Adoption'), findsNothing);
          } else {
            expect(tester.widget<DashboardShortcut>(tile).count,
                item == InstituteDestination.reports ? 7 : 0);
          }
          await tester.tap(tile);
          await tester.pumpAndSettle();
          expect(find.text('Opened ${item.name}'), findsOneWidget);
          if (item != InstituteDestination.adoption) {
            await tester.tap(find.byIcon(Icons.home));
            await tester.pumpAndSettle();
          }
        }
      });
    }
  }
}
