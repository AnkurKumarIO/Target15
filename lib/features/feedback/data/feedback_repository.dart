import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_client.dart';
import '../../auth/data/dev_auth_provider.dart';

/// Maximum message length enforced across both feedback forms and the database.
const int maxFeedbackMessageLength = 2000;

/// Retention duration after a problem report is marked resolved.
const Duration resolvedProblemRetention = Duration(days: 15);

/// Recorded student app review entry.
class AppReviewRecord {
  const AppReviewRecord({
    this.id = '',
    this.userId = '',
    required this.rating,
    required this.message,
    required this.appVersion,
    required this.platform,
    required this.createdAt,
    this.fullName,
    this.rollNo,
    this.email,
  });

  final String id;
  final String userId;
  final int rating;
  final String message;
  final String appVersion;
  final String platform;
  final DateTime createdAt;
  final String? fullName;
  final String? rollNo;
  final String? email;

  factory AppReviewRecord.fromJson(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    return AppReviewRecord(
      id: (row['id'] as String?) ?? '',
      userId: (row['user_id'] as String?) ?? '',
      rating: (row['rating'] as num).toInt(),
      message: (row['message'] as String?) ?? '',
      appVersion: (row['app_version'] as String?) ?? '',
      platform: (row['platform'] as String?) ?? '',
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
      fullName: profile?['full_name'] as String?,
      rollNo: profile?['roll_no'] as String?,
      email: profile?['email'] as String?,
    );
  }
}

/// Recorded student problem report entry.
class ProblemReportRecord {
  const ProblemReportRecord({
    this.id = '',
    this.userId = '',
    required this.message,
    required this.appVersion,
    required this.platform,
    required this.status,
    required this.createdAt,
    this.resolvedAt,
    this.fullName,
    this.rollNo,
    this.email,
  });

  final String id;
  final String userId;
  final String message;
  final String appVersion;
  final String platform;
  final String status;
  final DateTime createdAt;
  final DateTime? resolvedAt;
  final String? fullName;
  final String? rollNo;
  final String? email;

  bool get isResolved => status == 'resolved';

  factory ProblemReportRecord.fromJson(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map<String, dynamic>?;
    final resolvedRaw = row['resolved_at'] as String?;
    return ProblemReportRecord(
      id: (row['id'] as String?) ?? '',
      userId: (row['user_id'] as String?) ?? '',
      message: (row['message'] as String?) ?? '',
      appVersion: (row['app_version'] as String?) ?? '',
      platform: (row['platform'] as String?) ?? '',
      status: (row['status'] as String?) ?? 'unresolved',
      createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
      resolvedAt:
          resolvedRaw == null ? null : DateTime.parse(resolvedRaw).toLocal(),
      fullName: profile?['full_name'] as String?,
      rollNo: profile?['roll_no'] as String?,
      email: profile?['email'] as String?,
    );
  }

  ProblemReportRecord copyWith({
    String? status,
    DateTime? resolvedAt,
    bool clearResolvedAt = false,
  }) =>
      ProblemReportRecord(
        id: id,
        userId: userId,
        message: message,
        appVersion: appVersion,
        platform: platform,
        status: status ?? this.status,
        createdAt: createdAt,
        resolvedAt: clearResolvedAt ? null : (resolvedAt ?? this.resolvedAt),
        fullName: fullName,
        rollNo: rollNo,
        email: email,
      );
}

/// Repository handling student feedback submissions and admin review/triage.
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

  Future<List<AppReviewRecord>> loadReviews();

  Future<List<ProblemReportRecord>> loadProblemReports();

  Future<int> unresolvedCount() async =>
      (await loadProblemReports()).where((report) => !report.isResolved).length;

  Future<void> setProblemReportResolved({
    required String reportId,
    required bool resolved,
  });
}

final feedbackRepositoryProvider = Provider<FeedbackRepository>((ref) {
  if (ref.watch(devModeProvider)) return PreviewFeedbackRepository();
  return _SupabaseFeedbackRepository(ref.watch(supabaseClientProvider));
});

final adminReviewsProvider = FutureProvider.autoDispose<List<AppReviewRecord>>(
  (ref) => ref.watch(feedbackRepositoryProvider).loadReviews(),
);

final unresolvedReportCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(feedbackRepositoryProvider).unresolvedCount(),
);

final adminProblemReportsProvider =
    FutureProvider.autoDispose<List<ProblemReportRecord>>(
  (ref) => ref.watch(feedbackRepositoryProvider).loadProblemReports(),
);

/// Returns a short platform identifier for feedback metadata.
String currentFeedbackPlatform() => defaultTargetPlatform.name;

String _truncate(String value, int maxLength) {
  final trimmed = value.trim();
  if (trimmed.length <= maxLength) return trimmed;
  return trimmed.substring(0, maxLength);
}

class _SupabaseFeedbackRepository extends FeedbackRepository {
  _SupabaseFeedbackRepository(this.client);

  // The Overview badge needs no report messages or student identities.
  @override
  Future<int> unresolvedCount() async => await client
      .from('app_problem_reports')
      .count(CountOption.exact)
      .eq('status', 'unresolved');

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

  @override
  Future<List<AppReviewRecord>> loadReviews() async {
    final rows = await client
        .from('app_reviews')
        .select(
            'id, user_id, rating, message, app_version, platform, created_at, profiles(full_name, roll_no, email)')
        .order('created_at', ascending: false)
        .timeout(const Duration(seconds: 15));
    return rows.map(AppReviewRecord.fromJson).toList();
  }

  @override
  Future<List<ProblemReportRecord>> loadProblemReports() async {
    try {
      await client
          .rpc<void>('purge_expired_resolved_problem_reports')
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // Keep loading reports even if cleanup RPC is unavailable.
    }
    final rows = await client
        .from('app_problem_reports')
        .select(
            'id, user_id, message, app_version, platform, status, resolved_at, created_at, profiles(full_name, roll_no, email)')
        .order('created_at', ascending: false)
        .timeout(const Duration(seconds: 15));
    return rows.map(ProblemReportRecord.fromJson).toList();
  }

  @override
  Future<void> setProblemReportResolved({
    required String reportId,
    required bool resolved,
  }) async {
    await client
        .from('app_problem_reports')
        .update({
          'status': resolved ? 'resolved' : 'unresolved',
          'resolved_at': resolved ? DateTime.now().toUtc().toIso8601String() : null,
        })
        .eq('id', reportId)
        .select('id')
        .single()
        .timeout(const Duration(seconds: 20));
  }
}

/// In-memory feedback repository used in dev preview mode and widget tests.
class PreviewFeedbackRepository extends FeedbackRepository {
  PreviewFeedbackRepository({
    List<AppReviewRecord>? initialReviews,
    List<ProblemReportRecord>? initialReports,
  })  : reviews = [...?initialReviews],
        problemReports = [...?initialReports];

  int _nextId = 0;
  final List<AppReviewRecord> reviews;
  final List<ProblemReportRecord> problemReports;

  @override
  Future<void> submitReview({
    required int rating,
    String message = '',
    String appVersion = '',
    String platform = '',
  }) async {
    RangeError.checkValueInInterval(rating, 1, 5, 'rating');
    reviews.insert(
      0,
      AppReviewRecord(
        id: 'preview-review-${_nextId++}',
        userId: 'preview-user',
        fullName: 'Preview Student',
        rollNo: 'BT23CSE001',
        email: 'preview@students.vnit.ac.in',
        rating: rating,
        message: _truncate(message, maxFeedbackMessageLength),
        appVersion: _truncate(appVersion, 40),
        platform: _truncate(platform, 20),
        createdAt: DateTime.now(),
      ),
    );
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
    problemReports.insert(
      0,
      ProblemReportRecord(
        id: 'preview-report-${_nextId++}',
        userId: 'preview-user',
        fullName: 'Preview Student',
        rollNo: 'BT23CSE001',
        email: 'preview@students.vnit.ac.in',
        message: cleanMessage,
        appVersion: _truncate(appVersion, 40),
        platform: _truncate(platform, 20),
        status: 'unresolved',
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<List<AppReviewRecord>> loadReviews() async => [...reviews];

  @override
  Future<List<ProblemReportRecord>> loadProblemReports() async {
    final cutoff = DateTime.now().subtract(resolvedProblemRetention);
    problemReports.removeWhere(
      (r) => r.isResolved && r.resolvedAt != null && r.resolvedAt!.isBefore(cutoff),
    );
    return [...problemReports];
  }

  @override
  Future<void> setProblemReportResolved({
    required String reportId,
    required bool resolved,
  }) async {
    final idx = problemReports.indexWhere((r) => r.id == reportId);
    if (idx < 0) return;
    problemReports[idx] = problemReports[idx].copyWith(
      status: resolved ? 'resolved' : 'unresolved',
      resolvedAt: resolved ? DateTime.now() : null,
      clearResolvedAt: !resolved,
    );
  }
}
