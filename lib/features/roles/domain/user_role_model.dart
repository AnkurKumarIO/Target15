import 'app_role.dart';

class UserRoleModel {
  const UserRoleModel({
    required this.id,
    required this.userId,
    required this.role,
    this.scopeId,
    this.portfolio,
    this.photoUrl,
  });

  final String id;
  final String userId;
  final AppRole role;
  final String? scopeId;
  final String? portfolio;
  final String? photoUrl;

  bool get hasPhoto => photoUrl != null && photoUrl!.trim().isNotEmpty;

  factory UserRoleModel.fromJson(Map<String, dynamic> json) {
    return UserRoleModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      role: AppRole.fromString(json['role'] as String),
      scopeId: json['scope_id'] as String?,
      portfolio: json['portfolio'] as String?,
      photoUrl: json['photo_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'role': role.toDbValue(),
      'scope_id': scopeId,
      'portfolio': portfolio,
      'photo_url': photoUrl,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserRoleModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          role == other.role &&
          scopeId == other.scopeId &&
          portfolio == other.portfolio &&
          photoUrl == other.photoUrl;

  @override
  int get hashCode =>
      id.hashCode ^
      userId.hashCode ^
      role.hashCode ^
      scopeId.hashCode ^
      portfolio.hashCode ^
      photoUrl.hashCode;
}
