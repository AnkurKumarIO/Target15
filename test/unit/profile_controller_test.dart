import 'dart:async';

import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/department_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

class _MockProfileRepository extends Mock implements ProfileRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const ProfileModel(id: 'fallback', email: 'fallback@example.com'),
    );
  });

  group('currentUserProvider & currentProfileProvider with Supabase auth stream',
      () {
    late _MockSupabaseClient mockSupabase;
    late _MockGoTrueClient mockAuth;
    late _MockProfileRepository mockRepo;
    late StreamController<AuthState> authController;
    User? activeUser;

    setUp(() {
      mockSupabase = _MockSupabaseClient();
      mockAuth = _MockGoTrueClient();
      mockRepo = _MockProfileRepository();
      authController = StreamController<AuthState>.broadcast();
      activeUser = null;

      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenAnswer((_) => activeUser);
      when(() => mockAuth.onAuthStateChange)
          .thenAnswer((_) => authController.stream);
    });

    tearDown(() async {
      await authController.close();
    });

    test('loads profile after authStateChanges emits signedIn', () async {
      const roleUser = User(
        id: 'role-user-1',
        appMetadata: <String, dynamic>{},
        userMetadata: <String, dynamic>{},
        aud: 'authenticated',
        createdAt: '2026-01-01T00:00:00.000Z',
        email: 'sample_role@roles.collegebuddy.vnit',
      );
      const ensuredProfile = ProfileModel(
        id: 'role-user-1',
        email: 'sample_role@roles.collegebuddy.vnit',
        isOnboarded: false,
      );

      when(() => mockRepo.getProfile('role-user-1'))
          .thenAnswer((_) async => null);
      when(
        () => mockRepo.ensureProfile(
          userId: 'role-user-1',
          email: 'sample_role@roles.collegebuddy.vnit',
        ),
      ).thenAnswer((_) async => ensuredProfile);

      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
          profileRepositoryProvider.overrideWithValue(mockRepo),
        ],
      );
      addTearDown(container.dispose);

      final profileSub = container.listen(currentProfileProvider, (_, __) {});
      addTearDown(profileSub.close);

      // Initially logged out
      expect(container.read(currentUserProvider), isNull);
      await Future<void>.delayed(Duration.zero);
      expect(profileSub.read().value, isNull);

      // Simulate Supabase sign-in
      activeUser = roleUser;
      authController.add(const AuthState(AuthChangeEvent.signedIn, null));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(container.read(currentUserProvider)?.id, 'role-user-1');
      expect(profileSub.read().value?.id, 'role-user-1');
      verify(
        () => mockRepo.ensureProfile(
          userId: 'role-user-1',
          email: 'sample_role@roles.collegebuddy.vnit',
        ),
      ).called(1);
    });

    test('updateProfile saves even when initial profile state was null',
        () async {
      const dept = DepartmentModel(
        id: 'dept-1',
        name: 'Computer Science and Engineering',
        code: 'CSE',
      );
      const cls = ClassModel(
        id: 'cls-1',
        departmentId: 'dept-1',
        year: 3,
        section: 'A',
      );
      const updatedProfile = ProfileModel(
        id: 'role-user-2',
        email: 'sample_role2@roles.collegebuddy.vnit',
        fullName: 'Role Holder',
        rollNo: 'BT22CSE001',
        departmentId: 'dept-1',
        year: 3,
        classId: 'cls-1',
        isOnboarded: true,
        department: dept,
        classModel: cls,
      );

      when(() => mockRepo.getProfile('role-user-2'))
          .thenAnswer((_) async => null);
      when(
        () => mockRepo.ensureProfile(
          userId: 'role-user-2',
          email: 'sample_role2@roles.collegebuddy.vnit',
        ),
      ).thenAnswer((_) async => null);
      when(() => mockRepo.updateProfile(any()))
          .thenAnswer((_) async => updatedProfile);

      final notifier = CurrentProfileNotifier(
        mockRepo,
        'role-user-2',
        userEmail: 'sample_role2@roles.collegebuddy.vnit',
      );
      await Future<void>.delayed(Duration.zero);

      final saved = await notifier.updateProfile(
        fullName: 'Role Holder',
        rollNo: 'BT22CSE001',
        departmentId: 'dept-1',
        year: 3,
        classId: 'cls-1',
      );

      expect(saved, isTrue);
      expect(notifier.state.value?.fullName, 'Role Holder');
      expect(notifier.state.value?.isOnboarded, isTrue);
    });

    test('updateProfile blocks changes once profile is already onboarded',
        () async {
      const existingOnboarded = ProfileModel(
        id: 'student-1',
        email: 'student1@students.vnit.ac.in',
        fullName: 'Ananya Rao',
        rollNo: 'BT23CSE002',
        departmentId: 'dept-cse',
        year: 2,
        classId: 'cls-cse-2a',
        isOnboarded: true,
      );

      when(() => mockRepo.getProfile('student-1'))
          .thenAnswer((_) async => existingOnboarded);

      final notifier = CurrentProfileNotifier(
        mockRepo,
        'student-1',
        userEmail: 'student1@students.vnit.ac.in',
      );
      await Future<void>.delayed(Duration.zero);

      final saved = await notifier.updateProfile(
        fullName: 'Spoofed Name',
        rollNo: 'BT23ECE099',
        departmentId: 'dept-ece',
        year: 4,
        classId: 'cls-ece-4a',
      );

      expect(saved, isFalse);
      expect(notifier.state.value?.departmentId, 'dept-cse');
      expect(notifier.state.value?.rollNo, 'BT23CSE002');
      verifyNever(() => mockRepo.updateProfile(any()));
    });

    test('updateProfile saves successfully when classId is omitted (optional section)',
        () async {
      const savedWithoutSection = ProfileModel(
        id: 'student-2',
        email: 'student2@students.vnit.ac.in',
        fullName: 'Riya Verma',
        rollNo: 'BT25CSE010',
        departmentId: 'dept-cse',
        year: 1,
        classId: null,
        isOnboarded: true,
      );

      when(() => mockRepo.getProfile('student-2'))
          .thenAnswer((_) async => null);
      when(() => mockRepo.ensureProfile(
            userId: 'student-2',
            email: 'student2@students.vnit.ac.in',
          )).thenAnswer((_) async => null);
      when(() => mockRepo.updateProfile(any()))
          .thenAnswer((_) async => savedWithoutSection);

      final notifier = CurrentProfileNotifier(
        mockRepo,
        'student-2',
        userEmail: 'student2@students.vnit.ac.in',
      );
      await Future<void>.delayed(Duration.zero);

      final saved = await notifier.updateProfile(
        fullName: 'Riya Verma',
        rollNo: 'BT25CSE010',
        departmentId: 'dept-cse',
        year: 1,
      );

      expect(saved, isTrue);
      final captured =
          verify(() => mockRepo.updateProfile(captureAny())).captured.single
              as ProfileModel;
      expect(captured.classId, isNull);
      expect(captured.isOnboarded, isTrue);
      expect(notifier.state.value?.classId, isNull);
    });
  });
}
