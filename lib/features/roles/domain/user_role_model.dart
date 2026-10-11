import 'app_role.dart';

class UserRoleModel {
  const UserRoleModel({
    required this.id,
    required this.userId,
    required this.role,
    this.scopeId,
  });

  final String id;
  final String userId;
  final AppRole role;
  final String? scopeId;

  factory UserRoleModel.fromJson(Map<String, dynamic> json) {
    return UserRoleModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      role: AppRole.fromString(json['role'] as String),
      scopeId: json['scope_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'role': role.toDbValue(),
      'scope_id': scopeId,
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
          scopeId == other.scopeId;

  @override
  int get hashCode =>
      id.hashCode ^ userId.hashCode ^ role.hashCode ^ scopeId.hashCode;
}
