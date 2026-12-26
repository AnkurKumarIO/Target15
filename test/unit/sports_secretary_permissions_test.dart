import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/post_schedule_formatter.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/domain/dept_council_member_model.dart';
import 'package:college_buddy/features/roles/domain/user_role_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Sports Secretary permissions', () {
    ProviderContainer makeContainer({
      required DevPreviewRole role,
      String departmentId = 'dept-cse',
      bool studentMode = false,
    }) {
      final container = ProviderContainer(
        overrides: [
          devModeProvider.overrideWith(
            (ref) => DevModeNotifier()..loginAsDev(),
          ),
          currentProfileProvider.overrideWith(
            (ref) => _FakeProfileNotifier(
              ProfileModel(
                id: 'dev-user-001',
                email: 'sports@students.vnit.ac.in',
                fullName: 'Sports Sec',
                departmentId: departmentId,
                year: 3,
                classId: 'cls-cse-3a',
                isOnboarded: true,
              ),
            ),
          ),
        ],
      );
      container.read(devRoleProvider.notifier).setRole(role);
      container.read(studentViewModeProvider.notifier).state = studentMode;
      return container;
    }

    test('can post only to own Sports feed, not the general dept feed', () {
      final container = makeContainer(role: DevPreviewRole.sportsSecretary);
      addTearDown(container.dispose);

      expect(container.read(canPostDeptProvider), isFalse);
      expect(container.read(canPostSportsProvider('dept-cse')), isTrue);
      expect(container.read(canPostSportsProvider('dept-ece')), isFalse);
      expect(container.read(canPostIntramuralProvider), isFalse);

      final roles = container.read(effectiveUserRolesProvider).value!;
      expect(roles.isSportsSec, isTrue);
      expect(roles.isSportsSecOf('dept-cse'), isTrue);
      expect(roles.isSportsSecOf('dept-ece'), isFalse);
      expect(roles.canPostToDept('dept-cse'), isFalse);
      expect(roles.primaryRoleModeLabel, 'Sports Mode');
    });

    test('cannot post to another department feed', () {
      final container = makeContainer(
        role: DevPreviewRole.sportsSecretary,
        departmentId: 'dept-ece',
      );
      addTearDown(container.dispose);

      expect(container.read(canPostDeptProvider), isFalse);
    });

    test('TNP and sports posts are filtered to the selected department',
        () async {
      final container = makeContainer(role: DevPreviewRole.student);
      addTearDown(container.dispose);

      final tnpPosts =
          await container.read(tnpPostsProvider('dept-cse').future);
      final sportsPosts =
          await container.read(sportsPostsProvider('dept-cse').future);

      expect(tnpPosts, isNotEmpty);
      expect(tnpPosts.every((post) => post.departmentId == 'dept-cse'), isTrue);
      expect(sportsPosts, isNotEmpty);
      expect(
        sportsPosts.every((post) => post.departmentId == 'dept-cse'),
        isTrue,
      );
      expect(
          await container.read(tnpPostsProvider('dept-ece').future), isEmpty);
      expect(
        await container.read(sportsPostsProvider('dept-ece').future),
        isEmpty,
      );
    });

    test('TNP Rep can post only to their department TNP feed', () {
      final roles = UserRolesState(
        roles: const [],
        deptCouncilRoles: [
          DeptCouncilMemberModel(
            id: 'tnp-cse',
            departmentId: 'dept-cse',
            userId: 'dev-user-001',
            post: 'tnp_rep',
            canPost: true,
            canManageMembers: false,
            createdAt: DateTime(2026),
          ),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          effectiveUserRolesProvider.overrideWithValue(AsyncValue.data(roles)),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(canPostTnpProvider('dept-cse')), isTrue);
      expect(container.read(canPostTnpProvider('dept-ece')), isFalse);
      expect(container.read(canPostTnpProvider(null)), isFalse);
      expect(roles.canPostToDept('dept-cse'), isFalse);
    });

    test('Admin can post to a department-scoped TNP or Sports feed', () {
      const roles = UserRolesState(
        roles: [
          UserRoleModel(
            id: 'admin',
            userId: 'admin-user',
            role: AppRole.admin,
          ),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          effectiveUserRolesProvider.overrideWithValue(const AsyncValue.data(roles)),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(canPostTnpProvider('dept-cse')), isTrue);
      expect(container.read(canPostSportsProvider('dept-cse')), isTrue);
      expect(container.read(canPostTnpProvider(null)), isFalse);
      expect(container.read(canPostSportsProvider(null)), isFalse);
    });

    test('student view mode disables department posting', () {
      final container = makeContainer(
        role: DevPreviewRole.sportsSecretary,
        studentMode: true,
      );
      addTearDown(container.dispose);

      expect(container.read(canPostDeptProvider), isFalse);
      expect(container.read(canPostSportsProvider('dept-cse')), isFalse);
      expect(container.read(canPostIntramuralProvider), isFalse);
    });
  });

  group('PostScheduleFormatter schedule metadata', () {
    test('composes and parses a scheduled sports notice', () {
      final raw = PostScheduleFormatter.composeBody(
        bodyText: 'Report in full kit 15 mins early.',
        category: 'Schedule',
        dateLabel: 'Sat, 12 Dec 2026',
        timeLabel: '6:30 AM - 8:30 AM',
        venueLabel: 'Main Ground',
        slots: const [
          ScheduleSlotItem(time: '6:30 AM', activity: 'Cricket trials'),
        ],
      );

      final parsed = PostScheduleFormatter.parseBody(raw);
      expect(parsed.category, 'Schedule');
      expect(parsed.dateLabel, 'Sat, 12 Dec 2026');
      expect(parsed.timeLabel, '6:30 AM - 8:30 AM');
      expect(parsed.venueLabel, 'Main Ground');
      expect(parsed.slots.single.activity, 'Cricket trials');
      expect(parsed.bodyText, 'Report in full kit 15 mins early.');
      expect(parsed.hasScheduleMetadata, isTrue);
    });

    test('remains backwards-compatible with standard posts', () {
      final raw = PostScheduleFormatter.composeBody(
        bodyText: 'Lab shifted to room 204.',
        category: 'Lab Update',
        dateLabel: 'Mon, 14 Dec 2026',
      );

      final parsed = PostScheduleFormatter.parseBody(raw);
      expect(parsed.category, 'Lab Update');
      expect(parsed.dateLabel, 'Mon, 14 Dec 2026');
      expect(parsed.bodyText, 'Lab shifted to room 204.');
    });
  });
}

class _FakeProfileNotifier extends StateNotifier<AsyncValue<ProfileModel?>>
    implements CurrentProfileNotifier {
  _FakeProfileNotifier(ProfileModel profile) : super(AsyncValue.data(profile));

  @override
  bool get isDev => true;

  @override
  Future<void> loadProfile() async {}

  @override
  Future<void> completeSection(ClassModel selected) async {
    throw UnsupportedError('Section selection is outside this fixture');
  }

  @override
  Future<bool> updateProfile({
    required String fullName,
    required String rollNo,
    required String departmentId,
    required int year,
    String? classId,
    DepartmentModel? department,
    ClassModel? classModel,
  }) async =>
      true;
}
