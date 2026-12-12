/// Model for a row in public.department_council_members.
///
/// Represents a user's position inside a department council.
/// Well-known [post] values: 'dr', 'adr', 'tnp_rep', 'sports_secretary', 'cr'.
/// Any custom string is valid — DR/ADR can create ad-hoc posts without a
/// schema change (e.g. 'cultural_secretary', 'tech_secretary').
class DeptCouncilMemberModel {
  const DeptCouncilMemberModel({
    required this.id,
    required this.departmentId,
    required this.userId,
    required this.post,
    this.classId,
    required this.canPost,
    this.canPostDeptNotices = false,
    required this.canManageMembers,
    this.grantedBy,
    required this.createdAt,
  });

  final String id;

  /// The department this membership belongs to.
  final String departmentId;

  final String userId;

  /// Free-text post name. Well-known: 'dr', 'adr', 'tnp_rep',
  /// 'sports_secretary', 'cr'. Custom strings are allowed.
  final String post;

  /// Non-null only when [post] == 'cr'. Scopes the CR to a specific class.
  final String? classId;

  /// Can this member publish to their primary channel (e.g. TNP/Sports/Class)?
  final bool canPost;

  /// Explicit DR-controlled permission to post under Department Notices
  /// (`group_type = 'department'`). Always effective for DR/ADR leads.
  final bool canPostDeptNotices;

  /// Can this member add / remove other dept council members?
  final bool canManageMembers;

  /// UUID of the user who granted this membership (audit trail).
  final String? grantedBy;

  final DateTime createdAt;

  // ── Convenience getters ─────────────────────────────────────────────────────

  bool get isDr  => post == 'dr';
  bool get isAdr => post == 'adr';

  /// DR or ADR — the two leads of a department council.
  bool get isLead => isDr || isAdr;

  bool get isCr            => post == 'cr';
  bool get isAcr           => post == 'acr';
  bool get isClassLead     => isCr || isAcr;
  bool get isTnpRep        => post == 'tnp_rep';
  bool get isSportsSec     => post == 'sports_secretary';
  bool get isTechSec       => post == 'technical_secretary';

  /// True for general/custom department council positions beyond DR/ADR,
  /// CR/ACR, TnP, and Sports (e.g. Technical Secretary, Cultural Secretary).
  /// These positions have no special rights outside Department Notices.
  bool get isOtherDeptPost =>
      !isLead && !isClassLead && !isTnpRep && !isSportsSec;

  /// DR and ADR always retain Department Notices rights; all other posts
  /// require explicit [canPostDeptNotices] approval from the DR.
  bool get canPostToDeptNotices => isLead || canPostDeptNotices;

  /// Human-readable label for display in the UI.
  String get displayPost {
    switch (post.trim().toLowerCase()) {
      case 'dr':
        return 'Department Representative (DR)';
      case 'adr':
        return 'Additional Department Representative (ADR)';
      case 'cr':
        return 'Class Representative (CR)';
      case 'acr':
        return 'Assistant Class Rep (ACR)';
      case 'tnp_rep':
        return 'TNP Representative';
      case 'sports_secretary':
        return 'Sports Secretary';
      case 'technical_secretary':
        return 'Technical Secretary';
      default:
        // Capitalise first letter of each word for custom posts
        return post
            .trim()
            .split(RegExp(r'[\s_]+'))
            .where((w) => w.isNotEmpty)
            .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
            .join(' ');
    }
  }

  // ── Serialisation ───────────────────────────────────────────────────────────

  factory DeptCouncilMemberModel.fromJson(Map<String, dynamic> json) {
    final postVal = json['post'] as String;
    final normalizedPost = postVal.trim().toLowerCase();
    return DeptCouncilMemberModel(
      id:                 json['id']             as String,
      departmentId:       json['department_id']  as String,
      userId:             json['user_id']        as String,
      post:               postVal,
      classId:            json['class_id']       as String?,
      canPost:            (json['can_post']             as bool?) ?? true,
      canPostDeptNotices: (json['can_post_dept_notices'] as bool?) ??
          (normalizedPost == 'dr' || normalizedPost == 'adr'),
      canManageMembers:   (json['can_manage_members']   as bool?) ?? false,
      grantedBy:          json['granted_by']     as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'id':                   id,
    'department_id':        departmentId,
    'user_id':              userId,
    'post':                 post,
    'class_id':             classId,
    'can_post':             canPost,
    'can_post_dept_notices': canPostDeptNotices,
    'can_manage_members':   canManageMembers,
    'granted_by':           grantedBy,
    'created_at':           createdAt.toIso8601String(),
  };

  // ── Equality ────────────────────────────────────────────────────────────────

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeptCouncilMemberModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          departmentId == other.departmentId &&
          userId == other.userId &&
          post == other.post &&
          classId == other.classId &&
          canPost == other.canPost &&
          canPostDeptNotices == other.canPostDeptNotices &&
          canManageMembers == other.canManageMembers;

  @override
  int get hashCode =>
      id.hashCode ^
      departmentId.hashCode ^
      userId.hashCode ^
      post.hashCode ^
      classId.hashCode ^
      canPost.hashCode ^
      canPostDeptNotices.hashCode ^
      canManageMembers.hashCode;

  @override
  String toString() =>
      'DeptCouncilMemberModel(post: $post, dept: $departmentId, '
      'canPost: $canPost, canPostDeptNotices: $canPostDeptNotices, '
      'canManage: $canManageMembers)';
}
