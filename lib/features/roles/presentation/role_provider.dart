import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../../auth/data/dev_auth_provider.dart';
import '../domain/app_role.dart';
import '../domain/user_role_model.dart';

class UserRolesState {
  const UserRolesState({
    required this.roles,
  });

  final List<UserRoleModel> roles;

  /// Check if user possesses a specific role
  bool hasRole(AppRole role) {
    if (isAdmin) return true; // Admins have super-user privileges
    return roles.any((r) => r.role == role);
  }

  /// Helper: Check if user is on the 14-member Student Council (or admin)
  bool get isCouncilMember =>
      isAdmin || roles.any((r) => r.role == AppRole.councilMember);

  /// Helper: Check if user is administrator
  bool get isAdmin => roles.any((r) => r.role == AppRole.admin);

  /// Helper: Check if user is Sports Secretary
  bool get isSportsSecretary =>
      isAdmin || roles.any((r) => r.role == AppRole.sportsSecretary);

  /// Helper: Check if user is Class Rep of a specific class
  bool isClassRepOf(String? classId) {
    if (isAdmin) return true;
    if (classId == null) return false;
    return roles.any((r) =>
        r.role == AppRole.classRep &&
        (r.scopeId == classId || r.scopeId == null));
  }

  /// Helper: Check if user is Department Rep (DR) of a specific class
  bool isClassDrOf(String? classId) {
    if (isAdmin) return true;
    if (classId == null) return false;
    return roles.any((r) =>
        r.role == AppRole.classDr &&
        (r.scopeId == classId || r.scopeId == null));
  }

  /// Helper: Check if user can track adoption for a class (DR, CR, Council, Admin)
  bool canTrackClassAdoption(String? classId) {
    if (isAdmin || isCouncilMember) return true;
    if (classId == null) return false;
    return isClassRepOf(classId) || isClassDrOf(classId);
  }

  /// Helper: Whether user has any adoption tracking permission
  bool get canTrackAdoption =>
      isAdmin ||
      isCouncilMember ||
      roles.any((r) => r.role == AppRole.classDr || r.role == AppRole.classRep);

  /// Helper: Check if user is authorized poster / member of a club
  bool isClubMemberOf(String? clubId) {
    if (isAdmin) return true;
    if (clubId == null) return false;
    return roles.any((r) =>
        r.role == AppRole.clubMember &&
        (r.scopeId == clubId || r.scopeId == null));
  }

  List<String> get roleNames =>
      roles.map((r) => r.role.displayName).toSet().toList();
}

/// Stream provider for current user roles in realtime from Supabase
final currentUserRolesProvider = StreamProvider<UserRolesState>((ref) {
  if (ref.watch(devModeProvider)) {
    return Stream.value(const UserRolesState(roles: [
      UserRoleModel(
        id: 'dev-role-1',
        userId: 'dev-user-001',
        role: AppRole.student,
      ),
    ]));
  }

  final supabase = ref.watch(supabaseClientProvider);
  final user = supabase.auth.currentUser;

  if (user == null) {
    return Stream.value(const UserRolesState(roles: []));
  }

  return supabase
      .from('user_roles')
      .stream(primaryKey: ['id'])
      .eq('user_id', user.id)
      .map((data) {
        final rolesList = data
            .map((item) => UserRoleModel.fromJson(item))
            .toList();
        return UserRolesState(roles: rolesList);
      });
});
