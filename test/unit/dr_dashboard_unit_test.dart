import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/dr/data/dr_providers.dart';
import 'package:college_buddy/features/dr/data/dr_repository.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/roles/domain/dept_council_member_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  group('ACR role support', () {
    test('DeptCouncilMemberModel & UserRolesState treat acr as class lead', () {
      final acr = DeptCouncilMemberModel(
        id: 'acr-1',
        departmentId: 'dept-cse',
        userId: 'stu-1',
        post: 'acr',
        classId: 'cls-cse-2a',
        canPost: true,
        canManageMembers: false,
        createdAt: DateTime(2026),
      );

      expect(acr.isAcr, isTrue);
      expect(acr.isClassLead, isTrue);
      expect(acr.displayPost, 'Assistant Class Rep (ACR)');

      final state = UserRolesState(
        roles: const [],
        deptCouncilRoles: [acr],
      );
      expect(state.isCr, isTrue);
      expect(state.isCrOf('cls-cse-2a'), isTrue);
      expect(state.isCrOf('cls-cse-3a'), isFalse);
    });
  });

  group('DrRosterData & DrActions', () {
    test('groups CRs and ACRs by year and TnP / Sports by branch', () {
      const roster = DrRosterData(
        classes: [
          ClassModel(id: 'c1', departmentId: 'dept-cse', year: 1, section: 'A'),
          ClassModel(id: 'c4', departmentId: 'dept-cse', year: 4, section: 'A'),
        ],
        members: [
          DrMemberAssignment(
            id: 'm1',
            departmentId: 'dept-cse',
            userId: 'u1',
            post: 'cr',
            fullName: 'Y1 CR',
            rollNo: 'BT26CSE001',
            email: 'u1@students.vnit.ac.in',
            classId: 'c1',
            classYear: 1,
          ),
          DrMemberAssignment(
            id: 'm2',
            departmentId: 'dept-cse',
            userId: 'u2',
            post: 'acr',
            fullName: 'Y4 ACR',
            rollNo: 'BT23CSE002',
            email: 'u2@students.vnit.ac.in',
            classId: 'c4',
            classYear: 4,
          ),
          DrMemberAssignment(
            id: 'm3',
            departmentId: 'dept-cse',
            userId: 'u3',
            post: 'tnp_rep',
            fullName: 'TnP 1',
            rollNo: 'BT23CSE010',
            email: 'u3@students.vnit.ac.in',
          ),
          DrMemberAssignment(
            id: 'm4',
            departmentId: 'dept-cse',
            userId: 'u4',
            post: 'sports_secretary',
            fullName: 'Sports 1',
            rollNo: 'BT24CSE011',
            email: 'u4@students.vnit.ac.in',
          ),
        ],
      );

      expect(roster.crsForYear(1).length, 1);
      expect(roster.acrsForYear(4).length, 1);
      expect(roster.crsForYear(2), isEmpty);
      expect(roster.tnpCoordinators.length, 1);
      expect(roster.sportsSecretaries.length, 1);
      expect(roster.totalClassRepsAssigned, 2);
    });

    test('appointMember and removeMember update dev roster cleanly', () async {
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(null);
      when(() => mockAuth.onAuthStateChange).thenAnswer(
        (_) => const Stream<AuthState>.empty(),
      );

      final container = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(mockSupabase)],
      );
      addTearDown(container.dispose);

      container.read(devModeProvider.notifier).loginAsDev();
      container.read(devRoleProvider.notifier).setRole(DevPreviewRole.dr);

      final initial = await container.read(drRosterProvider.future);
      expect(initial.tnpCoordinators.length, 1);

      const candidate = ProfileModel(
        id: 'stu-new-tnp',
        email: 'bt25cse020@students.vnit.ac.in',
        fullName: 'Riya Joshi',
        rollNo: 'BT25CSE020',
        departmentId: 'dept-cse',
        year: 3,
      );

      await container.read(drActionsProvider).appointMember(
            departmentId: 'dept-cse',
            profile: candidate,
            post: 'tnp_rep',
            targetYear: 3,
          );

      final updated = await container.read(drRosterProvider.future);
      expect(updated.tnpCoordinators.length, 2);
      expect(
        updated.tnpCoordinators.any((m) => m.userId == 'stu-new-tnp'),
        isTrue,
      );

      final addedId = updated.tnpCoordinators
          .firstWhere((m) => m.userId == 'stu-new-tnp')
          .id;
      await container.read(drActionsProvider).removeMember(addedId);

      final afterRemove = await container.read(drRosterProvider.future);
      expect(afterRemove.tnpCoordinators.length, 1);
    });

    test('DrDeptStudentsStats groups all 4 years and sorts each year naturally by roll number',
        () {
      final stats = DrDeptStudentsStats.fromRows(
        DrRepository.devSampleDeptRows,
      );

      expect(stats.totalCount, 8);
      expect(stats.studentsForYear(1).length, 3);
      expect(stats.studentsForYear(2).length, 2);
      expect(stats.studentsForYear(3).length, 2);
      expect(stats.studentsForYear(4).length, 1);

      expect(
        stats.studentsForYear(1).map((s) => s.rollNo).toList(),
        ['BT26CSE001', 'BT26CSE002', 'BT26CSE010'],
      );
      expect(stats.studentsForYear(1).first.fullName, 'Ananya Patil');
      expect(
        stats.studentsForYear(1).first.email,
        'bt26cse001@students.vnit.ac.in',
      );
    });

    test('case-insensitive post normalization maps identical custom posts together',
        () {
      expect(canonicalDeptPostKey('Cultural Secretary'), 'cultural_secretary');
      expect(canonicalDeptPostKey('cultural   secretary'), 'cultural_secretary');
      expect(canonicalDeptPostKey('CULTURAL_SECRETARY'), 'cultural_secretary');
      expect(canonicalDeptPostKey('TnP Secretary'), 'tnp_rep');
      expect(canonicalDeptPostKey('Technical Secretary'), 'technical_secretary');

      expect(
        resolveCustomDeptPostKey(
          'cultural secretary',
          existingPosts: const ['Cultural Secretary'],
        ),
        'Cultural Secretary',
      );

      expect(
        resolveCustomDeptPostKey(
          'Cultural Secretary',
          existingPosts: const ['tnp_rep'],
        ),
        'cultural_secretary',
      );
    });

    test('DrRosterData groups custom posts case-insensitively and exposes ADR/Tech',
        () {
      const roster = DrRosterData(
        classes: [],
        members: [
          DrMemberAssignment(
            id: 'm1',
            departmentId: 'dept-cse',
            userId: 'u1',
            post: 'adr',
            fullName: 'ADR One',
            rollNo: 'BT23CSE001',
            email: 'u1@students.vnit.ac.in',
          ),
          DrMemberAssignment(
            id: 'm2',
            departmentId: 'dept-cse',
            userId: 'u2',
            post: 'technical_secretary',
            fullName: 'Tech One',
            rollNo: 'BT24CSE002',
            email: 'u2@students.vnit.ac.in',
          ),
          DrMemberAssignment(
            id: 'm3',
            departmentId: 'dept-cse',
            userId: 'u3',
            post: 'Cultural Secretary',
            fullName: 'Cult One',
            rollNo: 'BT24CSE003',
            email: 'u3@students.vnit.ac.in',
          ),
          DrMemberAssignment(
            id: 'm4',
            departmentId: 'dept-cse',
            userId: 'u4',
            post: 'cultural_secretary',
            fullName: 'Cult Two',
            rollNo: 'BT25CSE004',
            email: 'u4@students.vnit.ac.in',
          ),
        ],
      );

      expect(roster.adrs.length, 1);
      expect(roster.technicalSecretaries.length, 1);
      expect(roster.customPostGroups.length, 1);
      expect(roster.customPostGroups.first.displayLabel, 'Cultural Secretary');
      expect(roster.customPostGroups.first.members.length, 2);
    });

    test('appointMember sets canManageMembers only for DR and ADR', () async {
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(null);
      when(() => mockAuth.onAuthStateChange).thenAnswer(
        (_) => const Stream<AuthState>.empty(),
      );

      final container = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(mockSupabase)],
      );
      addTearDown(container.dispose);

      container.read(devModeProvider.notifier).loginAsDev();
      container.read(devRoleProvider.notifier).setRole(DevPreviewRole.dr);

      const candidate = ProfileModel(
        id: 'stu-adr-1',
        email: 'bt24cse099@students.vnit.ac.in',
        fullName: 'Nikhil Rao',
        rollNo: 'BT24CSE099',
        departmentId: 'dept-cse',
        year: 3,
      );

      await container.read(drActionsProvider).appointMember(
            departmentId: 'dept-cse',
            profile: candidate,
            post: 'adr',
          );
      await container.read(drActionsProvider).appointMember(
            departmentId: 'dept-cse',
            profile: candidate,
            post: 'cultural_secretary',
          );

      final roster = await container.read(drRosterProvider.future);
      expect(roster.adrs.single.canManageMembers, isTrue);
      expect(roster.adrs.single.canPostDeptNotices, isTrue);
      expect(
        roster.customPostGroups.single.members.single.canManageMembers,
        isFalse,
      );
      expect(
        roster.customPostGroups.single.members.single.canPostDeptNotices,
        isFalse,
      );
    });

    test('setGroupDeptNoticePermission toggles canPostDeptNotices across a cohort/post',
        () async {
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(null);
      when(() => mockAuth.onAuthStateChange).thenAnswer(
        (_) => const Stream<AuthState>.empty(),
      );

      final container = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(mockSupabase)],
      );
      addTearDown(container.dispose);

      container.read(devModeProvider.notifier).loginAsDev();
      container.read(devRoleProvider.notifier).setRole(DevPreviewRole.dr);

      final initial = await container.read(drRosterProvider.future);
      expect(initial.tnpCoordinators.single.canPostDeptNotices, isFalse);

      await container.read(drActionsProvider).setGroupDeptNoticePermission(
            groupKey: 'post_tnp_rep',
            members: initial.tnpCoordinators,
            enabled: true,
          );

      final updated = await container.read(drRosterProvider.future);
      expect(updated.tnpCoordinators.single.canPostDeptNotices, isTrue);
      expect(container.read(drDeptNoticeDefaultsProvider)['post_tnp_rep'], isTrue);
    });

    test('non-DR/ADR dept council members can only post to Dept Notices when granted',
        () async {
      final techSecNoPerm = DeptCouncilMemberModel(
        id: 'dc-tech-1',
        departmentId: 'dept-cse',
        userId: 'u-tech',
        post: 'technical_secretary',
        canPost: true,
        canPostDeptNotices: false,
        canManageMembers: false,
        createdAt: DateTime(2026),
      );
      final techSecGranted = DeptCouncilMemberModel.fromJson({
        'id': 'dc-tech-2',
        'department_id': 'dept-cse',
        'user_id': 'u-tech',
        'post': 'technical_secretary',
        'can_post': true,
        'can_post_dept_notices': true,
        'can_manage_members': false,
        'created_at': DateTime(2026).toIso8601String(),
      });

      final noPermState = UserRolesState(
        roles: const [],
        deptCouncilRoles: [techSecNoPerm],
      );
      expect(noPermState.canOpenDeptNoticesDashboard, isTrue);
      expect(noPermState.canPostToDept('dept-cse'), isFalse);
      expect(noPermState.canManageDeptCouncilOf('dept-cse'), isFalse);
      expect(noPermState.isCr, isFalse);
      expect(noPermState.isTnpRep, isFalse);
      expect(noPermState.isSportsSec, isFalse);
      expect(noPermState.canTrackAdoption, isFalse);

      final grantedState = UserRolesState(
        roles: const [],
        deptCouncilRoles: [techSecGranted],
      );
      expect(grantedState.canOpenDeptNoticesDashboard, isTrue);
      expect(grantedState.canPostToDept('dept-cse'), isTrue);
      expect(grantedState.canPostToDept('dept-ece'), isFalse);

      // General dept council role (DevPreviewRole.techSecretary) has NO Campus post button
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(null);
      when(() => mockAuth.onAuthStateChange).thenAnswer(
        (_) => const Stream<AuthState>.empty(),
      );
      final container = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(mockSupabase)],
      );
      addTearDown(container.dispose);
      container.read(devModeProvider.notifier).loginAsDev();
      container
          .read(devRoleProvider.notifier)
          .setRole(DevPreviewRole.techSecretary);
      expect(container.read(canCreateCampusPostProvider), isFalse);
    });
  });
}
