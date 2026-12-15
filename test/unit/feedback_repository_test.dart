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

      expect(repo.reviews, hasLength(2));
      expect(repo.reviews[0].rating, 5);
      expect(repo.reviews[0].message, isEmpty);
      expect(repo.reviews[1].rating, 4);
      expect(repo.reviews[1].message, 'Great attendance tracker!');
      expect(repo.reviews[1].appVersion, '1.0.16');
    });

    test('requires a non-empty message for problem reports and defaults unresolved',
        () async {
      final repo = PreviewFeedbackRepository();

      await expectLater(
        () => repo.submitProblemReport(message: '   '),
        throwsArgumentError,
      );

      await repo.submitProblemReport(
        message: '  Push notification did not open post  ',
        appVersion: '1.0.16',
        platform: 'android',
      );

      expect(repo.problemReports, hasLength(1));
      expect(
        repo.problemReports.single.message,
        'Push notification did not open post',
      );
      expect(repo.problemReports.single.status, 'unresolved');
      expect(repo.problemReports.single.appVersion, '1.0.16');
    });
  });
}
