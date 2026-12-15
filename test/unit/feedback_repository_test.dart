import 'package:college_buddy/features/feedback/data/feedback_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PreviewFeedbackRepository', () {
    test('validates 1-5 rating and allows optional message for reviews',
        () async {
      final repo = PreviewFeedbackRepository();

      await expectLater(
        () => repo.submitReview(rating: 0),
        throwsRangeError,
      );
      await expectLater(
        () => repo.submitReview(rating: 6),
        throwsRangeError,
      );

      await repo.submitReview(
        rating: 5,
        message: '   ',
        appVersion: '1.0.16',
        platform: 'android',
      );
      await repo.submitReview(
        rating: 4,
        message: '  Great attendance tracker!  ',
        appVersion: '1.0.16',
        platform: 'android',
      );

      final loaded = await repo.loadReviews();
      expect(loaded, hasLength(2));
      expect(loaded[0].rating, 4);
      expect(loaded[0].message, 'Great attendance tracker!');
      expect(loaded[0].appVersion, '1.0.16');
      expect(loaded[1].rating, 5);
      expect(loaded[1].message, isEmpty);
    });

    test(
        'requires a non-empty message, toggles resolved status, and purges resolved reports after 15 days',
        () async {
      final expiredResolved = ProblemReportRecord(
        id: 'old-resolved',
        userId: 'u1',
        fullName: 'Old Student',
        rollNo: 'BT22CSE010',
        email: 'old@students.vnit.ac.in',
        message: 'Fixed long ago',
        appVersion: '1.0.14',
        platform: 'android',
        status: 'resolved',
        createdAt: DateTime.now().subtract(const Duration(days: 20)),
        resolvedAt: DateTime.now().subtract(const Duration(days: 16)),
      );
      final recentResolved = ProblemReportRecord(
        id: 'recent-resolved',
        userId: 'u2',
        fullName: 'Recent Student',
        rollNo: 'BT23CSE020',
        email: 'recent@students.vnit.ac.in',
        message: 'Fixed 3 days ago',
        appVersion: '1.0.15',
        platform: 'android',
        status: 'resolved',
        createdAt: DateTime.now().subtract(const Duration(days: 5)),
        resolvedAt: DateTime.now().subtract(const Duration(days: 3)),
      );

      final repo = PreviewFeedbackRepository(
        initialReports: [expiredResolved, recentResolved],
      );

      await expectLater(
        () => repo.submitProblemReport(message: '   '),
        throwsArgumentError,
      );

      await repo.submitProblemReport(
        message: '  Push notification did not open post  ',
        appVersion: '1.0.16',
        platform: 'android',
      );

      final reports = await repo.loadProblemReports();
      expect(reports, hasLength(2));
      expect(reports.any((r) => r.id == 'old-resolved'), isFalse);
      expect(reports[0].message, 'Push notification did not open post');
      expect(reports[0].status, 'unresolved');

      await repo.setProblemReportResolved(
        reportId: reports[0].id,
        resolved: true,
      );
      var updated = await repo.loadProblemReports();
      expect(updated.first.isResolved, isTrue);
      expect(updated.first.resolvedAt, isNotNull);

      await repo.setProblemReportResolved(
        reportId: reports[0].id,
        resolved: false,
      );
      updated = await repo.loadProblemReports();
      expect(updated.first.isResolved, isFalse);
      expect(updated.first.resolvedAt, isNull);
    });
  });
}
