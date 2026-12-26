import 'package:college_buddy/core/models/post_attachment.dart';

enum GroupType { club, classGroup, department, tnp, sports, intramural, mentor, mentorYear }

extension GroupTypeX on GroupType {
  String get apiValue {
    switch (this) {
      case GroupType.club: return 'club';
      case GroupType.classGroup: return 'class';
      case GroupType.department: return 'department';
      case GroupType.tnp: return 'tnp';
      case GroupType.sports: return 'sports';
      case GroupType.intramural: return 'intramural';
      case GroupType.mentor: return 'mentor';
      case GroupType.mentorYear: return 'mentor_year';
    }
  }

  static GroupType fromApi(String value) {
    switch (value) {
      case 'club': return GroupType.club;
      case 'class': return GroupType.classGroup;
      case 'department': return GroupType.department;
      case 'tnp': return GroupType.tnp;
      case 'sports': return GroupType.sports;
      case 'intramural': return GroupType.intramural;
      case 'mentor': return GroupType.mentor;
      case 'mentor_year': return GroupType.mentorYear;
      default: return GroupType.club;
    }
  }
}

class GroupPostModel {
  const GroupPostModel({
    required this.id,
    required this.authorId,
    required this.groupType,
    this.clubId,
    this.classId,
    this.departmentId,
    this.mentorYear,
    this.title,
    required this.body,
    this.imageUrls = const [],
    this.attachments = const [],
    this.links = const [],
    this.isApproved = false,
    required this.createdAt,
    this.authorName,
    this.authorRole,
    this.authorContext,
  });

  final String id;
  final String authorId;
  final GroupType groupType;
  final String? clubId;
  final String? classId;
  final String? departmentId;
  final int? mentorYear;
  final String? title;
  final String body;
  final List<String> imageUrls;
  final List<PostAttachment> attachments;
  final List<PostLink> links;
  final bool isApproved;
  final DateTime createdAt;
  final String? authorName;
  final String? authorRole;
  final String? authorContext;

  factory GroupPostModel.fromJson(Map<String, dynamic> json) {
    return GroupPostModel(
      id: json['id'] as String,
      authorId: json['author_id'] as String,
      groupType: GroupTypeX.fromApi(json['group_type'] as String),
      clubId: json['club_id'] as String?,
      classId: json['class_id'] as String?,
      departmentId: json['department_id'] as String?,
      mentorYear: json['mentor_year'] as int?,
      title: json['title'] as String?,
      body: json['body'] as String,
      imageUrls: (json['image_urls'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      attachments: PostAttachment.parseList(json['attachments']),
      links: PostLink.parseList(json['links']),
      isApproved: (json['is_approved'] as bool?) ?? false,
      createdAt: DateTime.parse(json['created_at'] as String),
      authorName: json['author_name'] as String? ??
          (json['profiles'] as Map<String, dynamic>?)?['full_name'] as String?,
      authorRole: json['author_role'] as String?,
      authorContext: json['author_context'] as String?,
    );
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'author_id': authorId,
      if (authorRole != null) 'author_role': authorRole,
      'group_type': groupType.apiValue,
      if (mentorYear != null) 'mentor_year': mentorYear,
      if (clubId != null) 'club_id': clubId,
      if (classId != null) 'class_id': classId,
      if (departmentId != null) 'department_id': departmentId,
      if (title != null) 'title': title,
      'body': body,
      'image_urls': imageUrls,
      'attachments': attachments.map((e) => e.toJson()).toList(),
      'links': links.map((e) => e.toJson()).toList(),
      'is_approved': isApproved,
    };
  }
}
