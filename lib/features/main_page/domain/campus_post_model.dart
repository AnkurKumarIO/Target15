import 'package:college_buddy/core/models/post_attachment.dart';

/// Supabase `timestamptz` values must include an explicit offset. Date/time
/// pickers return local device time, so serialise it as UTC and let the client
/// convert it back to local time when displaying it.
String _toSupabaseTimestamp(DateTime value) => value.toUtc().toIso8601String();

enum PostKind {
  event,
  recruitment,
  notice;

  String get apiValue => name;

  static PostKind fromString(String val) {
    switch (val.toLowerCase()) {
      case 'event':
        return PostKind.event;
      case 'recruitment':
        return PostKind.recruitment;
      case 'notice':
      default:
        return PostKind.notice;
    }
  }

  String get displayName {
    switch (this) {
      case PostKind.event:
        return 'Event';
      case PostKind.recruitment:
        return 'Recruitment';
      case PostKind.notice:
        return 'Notice';
    }
  }
}

enum PostStatus {
  pending,
  approved,
  rejected;

  String get apiValue => name;

  static PostStatus fromString(String val) {
    switch (val.toLowerCase()) {
      case 'approved':
        return PostStatus.approved;
      case 'rejected':
        return PostStatus.rejected;
      case 'pending':
      default:
        return PostStatus.pending;
    }
  }

  String get displayName {
    switch (this) {
      case PostStatus.pending:
        return 'Pending Approval';
      case PostStatus.approved:
        return 'Approved';
      case PostStatus.rejected:
        return 'Rejected';
    }
  }
}

enum CampusPostAudience {
  everyone,
  firstYear,
  secondYear,
  thirdYear,
  departmentCouncil,
  specificDr;

  String get apiValue {
    switch (this) {
      case CampusPostAudience.everyone:
        return 'everyone';
      case CampusPostAudience.firstYear:
        return 'year_1';
      case CampusPostAudience.secondYear:
        return 'year_2';
      case CampusPostAudience.thirdYear:
        return 'year_3';
      case CampusPostAudience.departmentCouncil:
        return 'department_council';
      case CampusPostAudience.specificDr:
        return 'specific_dr';
    }
  }

  String get displayName {
    switch (this) {
      case CampusPostAudience.everyone:
        return 'Campus-wide (everyone)';
      case CampusPostAudience.firstYear:
        return 'Council to Year 1';
      case CampusPostAudience.secondYear:
        return 'Council to Year 2';
      case CampusPostAudience.thirdYear:
        return 'Council to Year 3';
      case CampusPostAudience.departmentCouncil:
        return 'Council to all DRs and ADRs';
      case CampusPostAudience.specificDr:
        return 'Council to selected DRs/ADRs';
    }
  }

  static CampusPostAudience fromString(String? value) {
    switch (value) {
      case 'year_1':
        return CampusPostAudience.firstYear;
      case 'year_2':
        return CampusPostAudience.secondYear;
      case 'year_3':
        return CampusPostAudience.thirdYear;
      case 'department_council':
        return CampusPostAudience.departmentCouncil;
      case 'specific_dr':
        return CampusPostAudience.specificDr;
      case 'everyone':
      default:
        return CampusPostAudience.everyone;
    }
  }
}

class CampusPostModel {
  const CampusPostModel({
    required this.id,
    required this.authorId,
    this.authorName,
    this.authorRole,
    this.authorContext,
    this.clubId,
    this.clubName,
    this.audience = CampusPostAudience.everyone,
    this.audienceTargetIds = const [],
    required this.kind,
    required this.title,
    required this.body,
    this.venue,
    this.startsAt,
    this.endsAt,
    this.posterUrl,
    this.attachments = const [],
    this.links = const [],
    this.status = PostStatus.pending,
    this.rejectionReason,
    this.approvedBy,
    required this.createdAt,
    this.version = 1,
    this.rsvpCount = 0,
    this.isRsvped = false,
  });

  final String id;
  final String authorId;
  final String? authorName;
  final String? authorRole;
  final String? authorContext;
  final String? clubId;
  final String? clubName;
  final CampusPostAudience audience;
  final List<String> audienceTargetIds;
  final PostKind kind;
  final String title;
  final String body;
  final String? venue;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String? posterUrl;
  final List<PostAttachment> attachments;
  final List<PostLink> links;
  final PostStatus status;
  final String? rejectionReason;
  final String? approvedBy;
  final DateTime createdAt;
  final int version;
  final int rsvpCount;
  final bool isRsvped;

  CampusPostModel copyWith({
    String? id,
    String? authorId,
    String? authorName,
    String? clubId,
    String? clubName,
    CampusPostAudience? audience,
    List<String>? audienceTargetIds,
    PostKind? kind,
    String? title,
    String? body,
    String? venue,
    DateTime? startsAt,
    DateTime? endsAt,
    String? posterUrl,
    List<PostAttachment>? attachments,
    List<PostLink>? links,
    PostStatus? status,
    bool resubmit = false,
    String? rejectionReason,
    String? approvedBy,
    DateTime? createdAt,
    int? version,
    int? rsvpCount,
    bool? isRsvped,
  }) {
    return CampusPostModel(
      id: id ?? this.id,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorRole: authorRole,
      authorContext: authorContext,
      clubId: clubId ?? this.clubId,
      clubName: clubName ?? this.clubName,
      audience: audience ?? this.audience,
      audienceTargetIds: audienceTargetIds ?? this.audienceTargetIds,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      body: body ?? this.body,
      venue: venue ?? this.venue,
      startsAt: startsAt ?? this.startsAt,
      endsAt: endsAt ?? this.endsAt,
      posterUrl: posterUrl ?? this.posterUrl,
      attachments: attachments ?? this.attachments,
      links: links ?? this.links,
      status: resubmit ? PostStatus.pending : status ?? this.status,
      rejectionReason:
          resubmit ? null : rejectionReason ?? this.rejectionReason,
      approvedBy: resubmit ? null : approvedBy ?? this.approvedBy,
      createdAt: createdAt ?? this.createdAt,
      version: version ?? this.version,
      rsvpCount: rsvpCount ?? this.rsvpCount,
      isRsvped: isRsvped ?? this.isRsvped,
    );
  }

  factory CampusPostModel.fromJson(Map<String, dynamic> json) {
    String? clubName;
    if (json['clubs'] != null && json['clubs'] is Map<String, dynamic>) {
      clubName = (json['clubs'] as Map<String, dynamic>)['name'] as String?;
    }

    String? authorName;
    if (json['profiles'] != null && json['profiles'] is Map<String, dynamic>) {
      authorName =
          (json['profiles'] as Map<String, dynamic>)['full_name'] as String?;
    }

    int rsvps = 0;
    if (json['rsvps'] != null && json['rsvps'] is List) {
      rsvps = (json['rsvps'] as List).length;
    } else if (json['rsvp_count'] != null) {
      rsvps = json['rsvp_count'] as int;
    }

    return CampusPostModel(
      id: json['id'] as String,
      authorId: json['author_id'] as String,
      authorName: json['author_name'] as String? ?? authorName,
      authorRole: json['author_role'] as String?,
      authorContext: json['author_context'] as String?,
      clubId: json['club_id'] as String?,
      clubName: clubName,
      audience: CampusPostAudience.fromString(json['audience'] as String?),
      audienceTargetIds:
          (json['audience_target_ids'] as List<dynamic>? ?? const [])
              .cast<String>(),
      kind: PostKind.fromString((json['kind'] as String?) ?? 'notice'),
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      venue: json['venue'] as String?,
      startsAt: json['starts_at'] != null
          ? DateTime.tryParse(json['starts_at'] as String)
          : null,
      endsAt: json['ends_at'] != null
          ? DateTime.tryParse(json['ends_at'] as String)
          : null,
      posterUrl: json['poster_url'] as String?,
      attachments: PostAttachment.parseList(json['attachments']),
      links: PostLink.parseList(json['links']),
      status: PostStatus.fromString((json['status'] as String?) ?? 'pending'),
      rejectionReason: json['rejection_reason'] as String?,
      approvedBy: json['approved_by'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      version: (json['version'] as int?) ?? 1,
      rsvpCount: rsvps,
      isRsvped: (json['is_rsvped'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'author_id': authorId,
      if (authorRole != null) 'author_role': authorRole,
      if (clubId != null) 'club_id': clubId,
      'audience': audience.apiValue,
      'audience_target_ids': audienceTargetIds,
      'kind': kind.apiValue,
      'title': title,
      'body': body,
      if (venue != null) 'venue': venue,
      if (startsAt != null) 'starts_at': _toSupabaseTimestamp(startsAt!),
      if (endsAt != null) 'ends_at': _toSupabaseTimestamp(endsAt!),
      if (posterUrl != null) 'poster_url': posterUrl,
      'attachments': attachments.map((e) => e.toJson()).toList(),
      'links': links.map((e) => e.toJson()).toList(),
      'status': status.apiValue,
      if (rejectionReason != null) 'rejection_reason': rejectionReason,
      if (approvedBy != null) 'approved_by': approvedBy,
    };
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      if (clubId != null) 'club_id': clubId,
      'audience': audience.apiValue,
      'audience_target_ids': audienceTargetIds,
      'kind': kind.apiValue,
      'title': title,
      'body': body,
      'venue': venue,
      'starts_at': startsAt == null ? null : _toSupabaseTimestamp(startsAt!),
      'ends_at': endsAt == null ? null : _toSupabaseTimestamp(endsAt!),
      if (posterUrl != null) 'poster_url': posterUrl,
      'attachments': attachments.map((e) => e.toJson()).toList(),
      'links': links.map((e) => e.toJson()).toList(),
      'status': status.apiValue,
      'rejection_reason': rejectionReason,
      'approved_by': approvedBy,
    };
  }
}

class CampusPostAudienceTarget {
  const CampusPostAudienceTarget({
    required this.userId,
    required this.displayName,
  });

  final String userId;
  final String displayName;
}
