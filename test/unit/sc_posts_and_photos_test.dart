import 'package:college_buddy/features/council/data/council_repository.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/models/notification_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

void main() {
  group('Student Council Post & Photo Helpers', () {
    test('resolveScPostLabel normalizes casing and matches existing posts', () {
      expect(
        resolveScPostLabel('general secretary (male)'),
        'General Secretary (Male)',
      );
      expect(
        resolveScPostLabel('  GENERAL SECRETARY (FEMALE) '),
        'General Secretary (Female)',
      );
      expect(
        resolveScPostLabel(
          'hostel   secretary',
          existingPosts: const ['Hostel Secretary', 'Joint Secretary'],
        ),
        'Hostel Secretary',
      );
      expect(resolveScPostLabel('   '), '');
    });

    test('ScPostOption.fromLabel resolves built-in and custom posts', () {
      expect(
        ScPostOption.fromLabel('General Secretary (Male)'),
        ScPostOption.generalSecretaryMale,
      );
      expect(
        ScPostOption.fromLabel('general secretary (female)'),
        ScPostOption.generalSecretaryFemale,
      );
      expect(
        ScPostOption.fromLabel('Hostel Secretary'),
        ScPostOption.others,
      );
      expect(ScPostOption.fromLabel('  '), isNull);
    });

    test('UserRoleModel parses portfolio and photo_url cleanly', () {
      final role = UserRoleModel.fromJson(const {
        'id': 'ur-1',
        'user_id': 'u-1',
        'role': 'council_member',
        'portfolio': 'General Secretary (Female)',
        'photo_url': 'https://example.supabase.co/sc_avatars/u-1.jpg',
      });

      expect(role.role, AppRole.councilMember);
      expect(role.portfolio, 'General Secretary (Female)');
      expect(role.photoUrl, 'https://example.supabase.co/sc_avatars/u-1.jpg');
      expect(role.hasPhoto, isTrue);
      expect(role.toJson()['photo_url'],
          'https://example.supabase.co/sc_avatars/u-1.jpg');
    });

    test('UserRolesState.needsScPhotoUpload tracks missing SC photo only', () {
      const missingPhoto = UserRolesState(
        roles: [
          UserRoleModel(
            id: 'r-1',
            userId: 'u-1',
            role: AppRole.councilMember,
            portfolio: 'General Secretary (Male)',
          ),
        ],
      );
      expect(missingPhoto.scPost, 'General Secretary (Male)');
      expect(missingPhoto.needsScPhotoUpload, isTrue);

      const withPhoto = UserRolesState(
        roles: [
          UserRoleModel(
            id: 'r-1',
            userId: 'u-1',
            role: AppRole.councilMember,
            portfolio: 'General Secretary (Male)',
            photoUrl: 'https://example.supabase.co/sc_avatars/u-1.jpg',
          ),
        ],
      );
      expect(withPhoto.needsScPhotoUpload, isFalse);

      const plainStudent = UserRolesState(
        roles: [
          UserRoleModel(id: 'r-2', userId: 'u-2', role: AppRole.student),
        ],
      );
      expect(plainStudent.needsScPhotoUpload, isFalse);
    });

    test('SC photo prompt notification routes SC members to /council/dashboard',
        () {
      final notif = NotificationModel(
        id: 'n-1',
        userId: 'u-1',
        title: 'Upload Your Student Council Photo',
        body: 'You have been appointed as General Secretary (Male).',
        type: AppNotificationType.general,
        targetRoute: '/council/dashboard',
        createdAt: DateTime(2026),
      );
      expect(notif.effectiveRoute, '/council/dashboard');

      const scRoles = UserRolesState(
        roles: [
          UserRoleModel(id: 'r-1', userId: 'u-1', role: AppRole.councilMember),
        ],
      );
      expect(
        resolveNotificationNavigationRoute(notif, scRoles, isStudentView: false),
        '/council/dashboard',
      );

      const studentRoles = UserRolesState(
        roles: [
          UserRoleModel(id: 'r-2', userId: 'u-2', role: AppRole.student),
        ],
      );
      expect(
        resolveNotificationNavigationRoute(
          notif,
          studentRoles,
          isStudentView: false,
        ),
        '/main-page',
      );
    });

    test('CouncilRepository enforces compulsory post on assign and update',
        () async {
      final repo = CouncilRepository(_MockSupabaseClient());

      await expectLater(
        repo.assignScMember(userId: 'u-1', post: '   '),
        throwsArgumentError,
      );
      await expectLater(
        repo.updateScMemberPortfolio('row-1', ''),
        throwsArgumentError,
      );
      await expectLater(
        repo.updateScMemberPhoto(userId: 'u-1', photoUrl: '  '),
        throwsArgumentError,
      );
    });

    test('compareScMembersByHierarchy orders heads, secretaries, and custom posts',
        () {
      const customPost = ScMemberAssignment(
        rowId: 'r-custom',
        userId: 'u-5',
        fullName: 'Zoya Khan',
        rollNo: 'BT23ARC005',
        email: 'zoya@students.vnit.ac.in',
        portfolio: 'Hostel Secretary',
      );
      const culturalSec = ScMemberAssignment(
        rowId: 'r-cult',
        userId: 'u-4',
        fullName: 'Kabir Verma',
        rollNo: 'BT23MEC021',
        email: 'kabir@students.vnit.ac.in',
        portfolio: 'Cultural Secretary',
      );
      const jointSec = ScMemberAssignment(
        rowId: 'r-joint',
        userId: 'u-3',
        fullName: 'Meera Joshi',
        rollNo: 'BT23CIV012',
        email: 'meera@students.vnit.ac.in',
        portfolio: 'Joint Secretary',
      );
      const gsFemale = ScMemberAssignment(
        rowId: 'r-gsf',
        userId: 'u-2',
        fullName: 'Ananya Rao',
        rollNo: 'BT22ECE014',
        email: 'ananya@students.vnit.ac.in',
        portfolio: 'General Secretary (Female)',
      );
      const gsMale = ScMemberAssignment(
        rowId: 'r-gsm',
        userId: 'u-1',
        fullName: 'Aarav Sharma',
        rollNo: 'BT22CSE001',
        email: 'aarav@students.vnit.ac.in',
        portfolio: 'General Secretary (Male)',
      );

      final list = [customPost, culturalSec, gsFemale, jointSec, gsMale]
        ..sort(compareScMembersByHierarchy);

      expect(
        list.map((m) => m.portfolio).toList(),
        [
          'General Secretary (Male)',
          'General Secretary (Female)',
          'Joint Secretary',
          'Cultural Secretary',
          'Hostel Secretary',
        ],
      );
      expect(isHeadTierScPost(gsMale.portfolio), isTrue);
      expect(isHeadTierScPost(gsFemale.portfolio), isTrue);
      expect(isHeadTierScPost(culturalSec.portfolio), isFalse);
    });
  });
}
