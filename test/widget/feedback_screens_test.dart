import 'package:college_buddy/features/about/about_screen.dart';
import 'package:college_buddy/features/feedback/data/feedback_repository.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/shell/presentation/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'Settings opens Review App (5 stars + optional message) and Report a Problem (compulsory message)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = PreviewFeedbackRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          feedbackRepositoryProvider.overrideWithValue(repo),
          installedVersionProvider.overrideWith((_) async => '1.0.16'),
          effectiveUserRolesProvider.overrideWithValue(
            const AsyncData(UserRolesState.empty()),
          ),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Open Review App from Settings
    final reviewTile = find.text('Review App');
    await tester.scrollUntilVisible(reviewTile, 200);
    await tester.pumpAndSettle();
    await tester.tap(reviewTile);
    await tester.pumpAndSettle();

    // Requires picking at least 1 star
    await tester.tap(find.text('Submit Review'));
    await tester.pumpAndSettle();
    expect(find.text('Please select a star rating.'), findsOneWidget);
    expect(repo.reviews, isEmpty);

    // Select 4 stars and submit without entering a message (optional)
    await tester.tap(find.byKey(const Key('review-star-4')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Review'));
    await tester.pumpAndSettle();

    expect(repo.reviews, hasLength(1));
    expect(repo.reviews.single.rating, 4);
    expect(repo.reviews.single.message, isEmpty);
    expect(repo.reviews.single.appVersion, '1.0.16');

    // Open Review App again and submit 5 stars + optional message
    await tester.scrollUntilVisible(find.text('Review App'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review App'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-star-5')));
    await tester.enterText(
        find.byType(TextFormField), 'Smooth experience so far');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Review'));
    await tester.pumpAndSettle();

    expect(repo.reviews, hasLength(2));
    expect(repo.reviews.first.rating, 5);
    expect(repo.reviews.first.message, 'Smooth experience so far');

    // Open Report a Problem from Settings
    final reportTile = find.text('Report a Problem');
    await tester.scrollUntilVisible(reportTile, 200);
    await tester.pumpAndSettle();
    await tester.tap(reportTile);
    await tester.pumpAndSettle();

    // Message is compulsory
    await tester.tap(find.text('Send Report'));
    await tester.pumpAndSettle();
    expect(find.text('Please describe the problem.'), findsOneWidget);
    expect(repo.problemReports, isEmpty);

    // Enter problem description and submit
    await tester.enterText(
      find.byType(TextFormField),
      'Dark mode toggle resets after restart',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send Report'));
    await tester.pumpAndSettle();

    expect(repo.problemReports, hasLength(1));
    expect(
      repo.problemReports.single.message,
      'Dark mode toggle resets after restart',
    );
    expect(repo.problemReports.single.status, 'unresolved');
    expect(repo.problemReports.single.appVersion, '1.0.16');
  });
}
