import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UserRolesState Helper Tests', () {
    test('Student role only', () {
      const state = UserRolesState(
        roles: [
          UserRoleModel(
            id: '1',
            userId: 'user-1',
            role: AppRole.student,
          ),
        ],
      );

      expect(state.hasRole(AppRole.student), isTrue);
      expect(state.hasRole(AppRole.councilMember), isFalse);
      expect(state.isCouncilMember, isFalse);
      expect(state.isAdmin, isFalse);
      expect(state.isSportsSecretary, isFalse);
      expect(state.isClassRepOf('class-123'), isFalse);
    });

    test('Council member role', () {
      const state = UserRolesState(
        roles: [
          UserRoleModel(
            id: '2',
            userId: 'user-2',
            role: AppRole.councilMember,
          ),
        ],
      );

      expect(state.hasRole(AppRole.councilMember), isTrue);
      expect(state.isCouncilMember, isTrue);
      expect(state.isAdmin, isFalse);
    });

    test('Admin has super-user role privileges', () {
      const state = UserRolesState(
        roles: [
          UserRoleModel(
            id: '3',
            userId: 'admin-1',
            role: AppRole.admin,
          ),
        ],
      );

      expect(state.isAdmin, isTrue);
      expect(state.isCouncilMember, isTrue);
      expect(state.hasRole(AppRole.student), isTrue);
      expect(state.hasRole(AppRole.sportsSecretary), isTrue);
      expect(state.isClassRepOf('any-class-id'), isTrue);
      expect(state.isClubMemberOf('any-club-id'), isTrue);
    });

    test('Class rep with specific class scope', () {
      const state = UserRolesState(
        roles: [
          UserRoleModel(
            id: '4',
            userId: 'cr-1',
            role: AppRole.classRep,
            scopeId: 'class-cse-3a',
          ),
        ],
      );

      expect(state.hasRole(AppRole.classRep), isTrue);
      expect(state.isClassRepOf('class-cse-3a'), isTrue);
      expect(state.isClassRepOf('class-cse-3b'), isFalse);
      expect(state.isCouncilMember, isFalse);
    });

    test('Sports secretary role', () {
      const state = UserRolesState(
        roles: [
          UserRoleModel(
            id: '5',
            userId: 'sec-1',
            role: AppRole.sportsSecretary,
          ),
        ],
      );

      expect(state.hasRole(AppRole.sportsSecretary), isTrue);
      expect(state.isSportsSecretary, isTrue);
      expect(state.isCouncilMember, isFalse);
    });

    test('Class DR role with tracking privileges', () {
      const state = UserRolesState(
        roles: [
          UserRoleModel(
            id: '6',
            userId: 'dr-1',
            role: AppRole.classDr,
            scopeId: 'class-cse-3a',
          ),
        ],
      );

      expect(state.hasRole(AppRole.classDr), isTrue);
      expect(state.isClassDrOf('class-cse-3a'), isTrue);
      expect(state.isClassDrOf('class-cse-3b'), isFalse);
      expect(state.canTrackAdoption, isTrue);
      expect(state.canTrackClassAdoption('class-cse-3a'), isTrue);
      expect(state.canTrackClassAdoption('class-cse-3b'), isFalse);
    });
  });
}
