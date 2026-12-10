/// Model for a row in public.club_members.
///
/// Represents a user's membership inside a club. Well-known [role] values:
/// 'head', 'core_member', 'member'. The head can delegate `can_post` to any
/// member and `can_manage_members` to core members without changing the
/// role label.
class ClubMemberModel {
  const ClubMemberModel({
    required this.id,
    required this.clubId,
    required this.userId,
    required this.role,
    this.canPost = false,
    this.canManageMembers = false,
    this.grantedBy,
    this.createdAt,
    this.fullName,
    this.rollNo,
    this.email,
  });

  final String id;
  final String clubId;
  final String userId;

  /// 'head' | 'core_member' | 'member'
  final String role;

  /// Can this member publish to the club's group feed?
  final bool canPost;

  /// Can this member add / remove other club members?
  /// True for the head; the head can delegate it to core members.
  final bool canManageMembers;

  /// UUID of the user who granted this membership (audit trail).
  final String? grantedBy;

  final DateTime? createdAt;

  // ── Joined profile fields (optional, filled by list queries) ───────────────

  final String? fullName;
  final String? rollNo;
  final String? email;

  // ── Convenience getters ─────────────────────────────────────────────────────

  bool get isHead => role == 'head';
  bool get isCoreMember => role == 'core_member';

  bool get canBeManagedByHead => !isHead;

  String get displayRole {
    switch (role) {
      case 'head':
        return 'Head';
      case 'core_member':
        return 'Core Member';
      default:
        return 'Member';
    }
  }

  // ── Serialisation ───────────────────────────────────────────────────────────

  factory ClubMemberModel.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    return ClubMemberModel(
      id: json['id'] as String,
      clubId: json['club_id'] as String,
      userId: json['user_id'] as String,
      role: (json['role'] as String?) ?? 'member',
      canPost: (json['can_post'] as bool?) ?? false,
      canManageMembers: (json['can_manage_members'] as bool?) ?? false,
      grantedBy: json['granted_by'] as String?,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'] as String),
      fullName: profile?['full_name'] as String?,
      rollNo: profile?['roll_no'] as String?,
      email: profile?['email'] as String?,
    );
  }

  Map<String, dynamic> toMembershipJson() => {
        'club_id': clubId,
        'user_id': userId,
        'role': role,
        'can_post': canPost,
        'can_manage_members': canManageMembers,
        if (grantedBy != null) 'granted_by': grantedBy,
      };

  ClubMemberModel copyWith({
    String? role,
    bool? canPost,
    bool? canManageMembers,
  }) {
    return ClubMemberModel(
      id: id,
      clubId: clubId,
      userId: userId,
      role: role ?? this.role,
      canPost: canPost ?? this.canPost,
      canManageMembers: canManageMembers ?? this.canManageMembers,
      grantedBy: grantedBy,
      createdAt: createdAt,
      fullName: fullName,
      rollNo: rollNo,
      email: email,
    );
  }

  // ── Equality ────────────────────────────────────────────────────────────────

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClubMemberModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          role == other.role &&
          canPost == other.canPost &&
          canManageMembers == other.canManageMembers;

  @override
  int get hashCode =>
      id.hashCode ^ role.hashCode ^ canPost.hashCode ^ canManageMembers.hashCode;

  @override
  String toString() =>
      'ClubMemberModel(club: $clubId, user: $userId, role: $role, '
      'canPost: $canPost, canManage: $canManageMembers)';
}
