import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_client.dart';
import '../../auth/data/dev_auth_provider.dart';

/// Maximum message length enforced across both feedback forms and the database.
const int maxFeedbackMessageLength = 2000;

/// Recorded student app review entry.
class AppReviewRecord {
  const AppReviewRecord({
    required this.rating,
    required this.message,
    required this.appVersion,
    required this.platform,
    required this.createdAt,
  });

  final int rating;
  final String message;
  final String appVersion;
  final String platform;
  final DateTime createdAt;
}

/// Recorded student problem report entry.
class ProblemReportRecord {
  const ProblemReportRecord({
    required this.message,
    required this.appVersion,
    required this.platform,
    required this.status,
    required this.createdAt,
  });

  final String message;
  final String appVersion;
  final String platform;
  final String status;
  final DateTime createdAt;
}

/// Repository handling student review and problem report submissions.
abstract class FeedbackRepository {
  Future<void> submitReview({
    required int rating,
    String message = '',
    String appVersion = '',
    String platform = '',
  });

  Future<void> submitProblemReport({
    required String message,
    String appVersion = '',
    String platform = '',
  });
}

final feedbackRepositoryProvider = Provider<FeedbackRepository>((ref) {
  if (ref.watch(devModeProvider)) return PreviewFeedbackRepository();
  return _SupabaseFeedbackRepository(ref.watch(supabaseClientProvider));
});

/// Returns a short platform identifier for feedback metadata.
String currentFeedbackPlatform() => defaultTargetPlatform.name;

String _truncate(String value, int maxLength) {
  final trimmed = value.trim();
  if (trimmed.length <= maxLength) return trimmed;
  return trimmed.substring(0, maxLength);
}

class _SupabaseFeedbackRepository extends FeedbackRepository {
  _SupabaseFeedbackRepository(this.client);

  final SupabaseClient client;

  @override
  Future<void> submitReview({
    required int rating,
    String message = '',
    String appVersion = '',
    String platform = '',
  }) async {
    RangeError.checkValueInInterval(rating, 1, 5, 'rating');
    await client.from('app_reviews').insert({
      'rating': rating,
      'message': _truncate(message, maxFeedbackMessageLength),
      'app_version': _truncate(appVersion, 40),
      'platform': _truncate(platform, 20),
    }).timeout(const Duration(seconds: 20));
  }

  @override
  Future<void> submitProblemReport({
    required String message,
    String appVersion = '',
    String platform = '',
  }) async {
    final cleanMessage = _truncate(message, maxFeedbackMessageLength);
    if (cleanMessage.isEmpty) {
      throw ArgumentError.value(message, 'message', 'Message is required.');
    }
    await client.from('app_problem_reports').insert({
      'message': cleanMessage,
      'app_version': _truncate(appVersion, 40),
      'platform': _truncate(platform, 20),
    }).timeout(const Duration(seconds: 20));
  }
}

/// In-memory feedback repository used in dev preview mode and widget tests.
class PreviewFeedbackRepository extends FeedbackRepository {
  final List<AppReviewRecord> reviews = [];
  final List<ProblemReportRecord> problemReports = [];

  @override
  Future<void> submitReview({
    required int rating,
    String message = '',
    String appVersion = '',
    String platform = '',
  }) async {
    RangeError.checkValueInInterval(rating, 1, 5, 'rating');
    reviews.add(AppReviewRecord(
      rating: rating,
      message: _truncate(message, maxFeedbackMessageLength),
      appVersion: _truncate(appVersion, 40),
      platform: _truncate(platform, 20),
      createdAt: DateTime.now(),
    ));
  }

  @override
  Future<void> submitProblemReport({
    required String message,
    String appVersion = '',
    String platform = '',
  }) async {
    final cleanMessage = _truncate(message, maxFeedbackMessageLength);
    if (cleanMessage.isEmpty) {
      throw ArgumentError.value(message, 'message', 'Message is required.');
    }
    problemReports.add(ProblemReportRecord(
      message: cleanMessage,
      appVersion: _truncate(appVersion, 40),
      platform: _truncate(platform, 20),
      status: 'unresolved',
      createdAt: DateTime.now(),
    ));
  }
}
