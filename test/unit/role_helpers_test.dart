import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/club_member_model.dart';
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

      // Core admin identity
      expect(state.isAdmin, isTrue);

      // Admin is NOT automatically a council member — they have a separate
      // dashboard and must not access SC approvals or SC-specific UI.
      expect(state.isCouncilMember, isFalse);

      // hasRole only checks the roles list literally — admin does not hold
      // every role, only AppRole.admin.
      expect(state.hasRole(AppRole.student), isFalse);
      expect(state.hasRole(AppRole.sportsSecretary), isFalse);

      // Admin cannot post to class channels — only the actual CR of a class.
      expect(state.isClassRepOf('any-class-id'), isFalse);

      // Admin can manage dept council assignments (assigns DRs/ADRs from /admin).
      expect(state.canManageDeptCouncilOf('any-dept-id'), isTrue);

      // Admin is NOT treated as a club member — club operations belong to
      // club heads and their delegated members only.
      expect(state.isClubMemberOf('any-club-id'), isFalse);

      // Admin CAN track adoption data from the admin console.
      expect(state.canTrackAdoption, isTrue);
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

  group('Club role helper tests', () {
    const headRow = ClubMemberModel(
      id: 'cm-1',
      clubId: 'club-acm',
      userId: 'head-1',
      role: 'head',
      canPost: true,
      canManageMembers: true,
    );
    const coreNoDelegation = ClubMemberModel(
      id: 'cm-2',
      clubId: 'club-acm',
      userId: 'core-1',
      role: 'core_member',
      canPost: true,
      canManageMembers: false,
    );
    const delegatedCore = ClubMemberModel(
      id: 'cm-3',
      clubId: 'club-acm',
      userId: 'core-2',
      role: 'core_member',
      canPost: true,
      canManageMembers: true,
    );
    const plainMember = ClubMemberModel(
      id: 'cm-4',
      clubId: 'club-acm',
      userId: 'member-1',
      role: 'member',
    );

    test('Head can post, manage, and is recognised', () {
      const state = UserRolesState(
        roles: [UserRoleModel(id: '1', userId: 'head-1', role: AppRole.student)],
        clubRoles: [headRow],
      );

      expect(state.isClubHeadOf('club-acm'), isTrue);
      expect(state.isClubHeadOf('club-ieee'), isFalse);
      expect(state.isClubHeadAnywhere, isTrue);
      expect(state.clubsLedBy, ['club-acm']);
      expect(state.canPostToClub('club-acm'), isTrue);
      expect(state.canPostToClub('club-ieee'), isFalse);
      expect(state.canManageClubMembersOf('club-acm'), isTrue);
      expect(state.canManageClubMembersOf('club-ieee'), isFalse);
      expect(state.hasAnyElevatedRole, isTrue);
      expect(state.primaryRoleModeLabel, 'Club Head Mode');
    });

    test('Core member can post but cannot manage without delegation', () {
      const state = UserRolesState(
        roles: [UserRoleModel(id: '1', userId: 'core-1', role: AppRole.student)],
        clubRoles: [coreNoDelegation],
      );

      expect(state.isClubHeadOf('club-acm'), isFalse);
      expect(state.canPostToClub('club-acm'), isTrue);
      expect(state.canManageClubMembersOf('club-acm'), isFalse);
      expect(state.hasAnyElevatedRole, isTrue);
      expect(state.primaryRoleModeLabel, 'Club Mode');
    });

    test('Delegated core member can manage', () {
      const state = UserRolesState(
        roles: [UserRoleModel(id: '1', userId: 'core-2', role: AppRole.student)],
        clubRoles: [delegatedCore],
      );

      expect(state.canManageClubMembersOf('club-acm'), isTrue);
      expect(state.isClubHeadOf('club-acm'), isFalse);
      expect(state.managedClubIds, ['club-acm']);
    });

    test('Head and delegated core shortcuts stay separate for the same user', () {
      const state = UserRolesState(
        roles: [UserRoleModel(id: '1', userId: 'head-1', role: AppRole.student)],
        clubRoles: [
          headRow,
          ClubMemberModel(
            id: 'cm-5',
            clubId: 'club-ieee',
            userId: 'head-1',
            role: 'core_member',
            canManageMembers: true,
          ),
        ],
      );
      expect(state.clubsLedBy, ['club-acm']);
      expect(state.coreManagedClubIds, ['club-ieee']);
      expect(state.managedClubIds, ['club-acm', 'club-ieee']);
    });

    test('managedClubIds excludes core memberships without delegation', () {
      const otherClub = ClubMemberModel(
        id: 'cm-6',
        clubId: 'club-ieee',
        userId: 'core-1',
        role: 'core_member',
        canPost: true,
        canManageMembers: true,
      );
      const state = UserRolesState(
        roles: [UserRoleModel(id: '1', userId: 'core-1', role: AppRole.student)],
        clubRoles: [coreNoDelegation, otherClub],
      );

      // 'club-acm' row is core WITHOUT delegation → excluded.
      expect(state.managedClubIds, ['club-ieee']);
      expect(state.clubsLedBy, isEmpty);
    });

    test('Plain member has no elevated club powers', () {
      const state = UserRolesState(
        roles: [UserRoleModel(id: '1', userId: 'member-1', role: AppRole.student)],
        clubRoles: [plainMember],
      );

      expect(state.isClubMemberOf('club-acm'), isTrue);
      expect(state.canPostToClub('club-acm'), isFalse);
      expect(state.canManageClubMembersOf('club-acm'), isFalse);
      expect(state.hasAnyElevatedRole, isFalse);
      expect(state.primaryRoleModeLabel, 'Role Mode');
    });

    test('Member with granted can_post but member label can post', () {
      const promoted = ClubMemberModel(
        id: 'cm-5',
        clubId: 'club-acm',
        userId: 'member-2',
        role: 'member',
        canPost: true,
      );
      const state = UserRolesState(
        roles: [UserRoleModel(id: '1', userId: 'member-2', role: AppRole.student)],
        clubRoles: [promoted],
      );

      expect(promoted.isCoreMember, isFalse);
      expect(state.canPostToClub('club-acm'), isTrue);
      expect(state.hasAnyElevatedRole, isTrue);
    });

    test('Admin passes all club checks', () {
      const state = UserRolesState(
        roles: [UserRoleModel(id: '1', userId: 'admin-1', role: AppRole.admin)],
      );

      // Admin does NOT receive club head / posting / management rights.
      // Club operations are self-governed by club heads and their delegates.
      // Admin manages clubs structurally from the admin console (activate /
      // deactivate clubs, assign heads via SC flow) — not by acting as a head.
      expect(state.isClubHeadOf('any-club'), isFalse);
      expect(state.isClubHeadAnywhere, isFalse);
      expect(state.canPostToClub('any-club'), isFalse);
      expect(state.canManageClubMembersOf('any-club'), isFalse);
      expect(state.isClubMemberOf('any-club-id'), isFalse);
    });
  });
}
