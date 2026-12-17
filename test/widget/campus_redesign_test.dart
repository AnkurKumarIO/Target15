import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/theme/app_theme.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/domain/post_schedule_formatter.dart';
import 'package:college_buddy/features/communities/presentation/widgets/class_schedule.dart';
import 'package:college_buddy/features/dr/data/dr_providers.dart';
import 'package:college_buddy/features/dr/data/dr_repository.dart';
import 'package:college_buddy/features/dr/presentation/screens/dr_overview_tab.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/main_page/presentation/screens/main_page_placeholder.dart';
import 'package:college_buddy/features/study_buddy/presentation/screens/set_reminders_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

class _Client extends Fake implements SupabaseClient {}

void main() {
  for (final dark in [false, true]) {
    Widget screen(Widget child, {List<Override> overrides = const []}) =>
        ProviderScope(
            overrides: [
              supabaseClientProvider.overrideWithValue(_Client()),
              currentUserProvider.overrideWithValue(null),
              devModeProvider
                  .overrideWith((ref) => DevModeNotifier()..loginAsDev()),
              ...overrides
            ],
            child: MaterialApp(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: Scaffold(
                    body: Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(width: 360, child: child)))));
    testWidgets('Club filter remains visible until cleared, dark=$dark',
        (tester) async {
      await tester.pumpWidget(screen(const MainPagePlaceholder(), overrides: [
        campusFeedProvider.overrideWith((ref) => Stream.value([]))
      ]));
      await tester.pumpAndSettle();
      final filters = find.byTooltip('Filter by club or date');
      await tester.tap(filters);
      await tester.pumpAndSettle();
      expect(find.text('Date'), findsOneWidget);
      await tester.tap(find.text('Club'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Club A'));
      await tester.pumpAndSettle();
      await tester.tap(filters);
      await tester.pumpAndSettle();
      expect(find.text('Club A'), findsOneWidget);
      final resetFilters = find.text('Reset Filters');
      await tester.ensureVisible(resetFilters);
      await tester.tap(resetFilters);
      await tester.pumpAndSettle();
      expect(find.text('Club A'), findsNothing);
    });
    testWidgets('Class schedule groups and orders time slots, dark=$dark',
        (tester) async {
      final now = DateTime.now();
      final post = GroupPostModel(
          id: '1',
          authorId: 'cr',
          groupType: GroupType.classGroup,
          createdAt: now,
          body: PostScheduleFormatter.composeBody(
              bodyText: 'Bring notes',
              dateLabel: PostScheduleFormatter.formatDate(
                  DateUtils.addDaysToDate(now, 7)),
              slots: const [
                ScheduleSlotItem(time: '1:30 PM', activity: 'Lab'),
                ScheduleSlotItem(time: '10:00 AM', activity: 'Tutorial')
              ]));
      await tester.pumpWidget(screen(SingleChildScrollView(
          child: ClassSchedule(posts: [post], cohort: 'CSE · Year 3 · A'))));
      expect(find.text('Lab'), findsNothing);
      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Tutorial')).dy,
          lessThan(tester.getTopLeft(find.text('Lab')).dy));
      await tester.tap(find.byTooltip('Return to today'));
      await tester.pumpAndSettle();
      expect(find.text('No class activities scheduled for this day.'),
          findsOneWidget);
    });
    testWidgets(
        'Adoption uses onboarding status and respects posting rights, dark=$dark',
        (tester) async {
      const scope = DrScopeInfo(
          departmentId: 'cse',
          departmentCode: 'CSE',
          departmentName: 'Computer Science',
          post: 'adr',
          canPost: false);
      await tester.pumpWidget(
          screen(DrOverviewTab(scope: scope, onSwitchTab: (_) {}), overrides: [
        drRosterProvider.overrideWith(
            (ref) async => const DrRosterData(classes: [], members: [])),
        departmentPostsProvider('cse').overrideWith((ref) => Stream.value([])),
        drDeptStudentsStatsProvider
            .overrideWith((ref) async => DrDeptStudentsStats.fromRows([
                  {'id': '1', 'year': 1, 'is_onboarded': true},
                  {'id': '2', 'is_onboarded': false}
                ]))
      ]));
      await tester.pumpAndSettle();
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('1 of 2 students'), findsOneWidget);
      expect(find.text('Post department notice'), findsNothing);
      expect(find.text('Post in main feed'), findsNothing);
    });
    testWidgets('Home highlights the closest future event, dark=$dark',
        (tester) async {
      final now = DateTime.now();
      final posts = [
        for (final days in [3, -1, 1])
          CampusPostModel(
              id: '$days',
              authorId: 'club',
              kind: PostKind.event,
              title: 'Event $days',
              body: 'Details',
              status: PostStatus.approved,
              startsAt: now.add(Duration(days: days)),
              createdAt: now)
      ];
      await tester.pumpWidget(screen(const MainPagePlaceholder(), overrides: [
        campusFeedProvider.overrideWith((ref) => Stream.value(posts))
      ]));
      await tester.pumpAndSettle();
      expect(
          find.descendant(
              of: find.byType(Card), matching: find.text('Event 1')),
          findsOneWidget);
      await tester.tap(find.text('View all'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text('Event 3')),
          findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('Event -1')),
          findsNothing);
    });
    testWidgets('Home feed does not display private reminders', (tester) async {
      await tester.pumpWidget(screen(const MainPagePlaceholder(), overrides: [
        campusFeedProvider.overrideWith((ref) => Stream.value([]))
      ]));
      await tester.pumpAndSettle();

      expect(find.text('Set reminders'), findsNothing);
      expect(find.textContaining('Add a reminder.'), findsNothing);
      expect(find.text('Campus Announcements'), findsOneWidget);
    });

    testWidgets('Set reminders form has a free-form name field',
        (tester) async {
      await tester.pumpWidget(screen(const SetRemindersScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(
          of: sheet,
          matching: find.byType(DropdownButtonFormField),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('Quiz, assignments, events, etc.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('Quiz or assignment'),
        ),
        findsNothing,
      );
    });
  }
}
