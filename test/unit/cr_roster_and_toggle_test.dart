import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/auth_repository.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/domain/post_schedule_formatter.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  group('Roll number natural sorting', () {
    test('sorts BT25CSE001 < BT25CSE002 < BT25CSE010 < null', () {
      const s10 = CrStudentEntry(
        id: '10',
        fullName: 'Devika',
        email: 'bt25cse010@students.vnit.ac.in',
        rollNo: 'BT25CSE010',
      );
      const s2 = CrStudentEntry(
        id: '2',
        fullName: 'Bhavna',
        email: 'bt25cse002@students.vnit.ac.in',
        rollNo: 'bt25cse002',
      );
      const s1 = CrStudentEntry(
        id: '1',
        fullName: 'Aarav',
        email: 'bt25cse001@students.vnit.ac.in',
        rollNo: 'BT25CSE001',
      );
      const sNull = CrStudentEntry(
        id: '0',
        fullName: 'Unassigned',
        email: 'unassigned@students.vnit.ac.in',
        rollNo: null,
      );

      final list = [sNull, s10, s2, s1]..sort(CrStudentEntry.sortByRoll);
      expect(list.map((e) => e.id).toList(), ['1', '2', '10', '0']);
    });

    test('compares unpadded numeric roll suffixes naturally', () {
      expect(compareRollNumbers('BT25CSE21', 'BT25CSE100'), lessThan(0));
      expect(compareRollNumbers('BT25CSE100', 'BT25CSE21'), greaterThan(0));
    });
  });

  group('PostScheduleFormatter', () {
    test('composes and parses schedule metadata round-trip cleanly', () {
      final raw = PostScheduleFormatter.composeBody(
        bodyText: 'Bring laptops and lab record.',
        category: 'Schedule',
        dateLabel: PostScheduleFormatter.formatDate(DateTime(2026, 12, 14)),
        timeLabel: '10:00 AM - 12:00 PM',
        venueLabel: 'CSE Lab 2',
        slots: const [
          ScheduleSlotItem(time: '10:00 AM', activity: 'OS Lab'),
          ScheduleSlotItem(time: '11:00 AM', activity: 'Viva'),
        ],
      );

      final parsed = PostScheduleFormatter.parseBody(raw);
      expect(parsed.hasScheduleMetadata, isTrue);
      expect(parsed.category, 'Schedule');
      expect(parsed.dateLabel, 'Mon, 14 Dec 2026');
      expect(parsed.timeLabel, '10:00 AM - 12:00 PM');
      expect(parsed.venueLabel, 'CSE Lab 2');
      expect(parsed.slots.length, 2);
      expect(parsed.slots[0].time, '10:00 AM');
      expect(parsed.slots[0].activity, 'OS Lab');
      expect(parsed.bodyText, 'Bring laptops and lab record.');
    });

    test('handles plain text announcements without schedule metadata', () {
      final parsed = PostScheduleFormatter.parseBody(
        'Regular class at 9 AM today. Check syllabus PDF below.',
      );
      expect(parsed.hasScheduleMetadata, isFalse);
      expect(
        parsed.bodyText,
        'Regular class at 9 AM today. Check syllabus PDF below.',
      );
    });
  });

  group('Student View Mode masking for CR role', () {
    test('toggling studentViewModeProvider hides CR powers cleanly', () async {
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
      container.read(devRoleProvider.notifier).setRole(DevPreviewRole.cr);

      // Pump microtask / await stream value
      await container.read(currentUserRolesProvider.future);

      final crRoles = container.read(effectiveUserRolesProvider).value!;
      expect(crRoles.isCr, isTrue);
      expect(crRoles.canTrackAdoption, isTrue);
      expect(crRoles.hasAnyElevatedRole, isTrue);

      // Enable Student Mode
      container.read(studentViewModeProvider.notifier).state = true;
      final maskedRoles = container.read(effectiveUserRolesProvider).value!;
      expect(maskedRoles.isCr, isFalse);
      expect(maskedRoles.canTrackAdoption, isFalse);
      expect(maskedRoles.hasAnyElevatedRole, isFalse);

      // Underlying DB/dev role remains intact so user can toggle back
      expect(container.read(currentUserRolesProvider).value!.isCr, isTrue);

      // Disable Student Mode -> CR powers return
      container.read(studentViewModeProvider.notifier).state = false;
      expect(container.read(effectiveUserRolesProvider).value!.isCr, isTrue);
    });

    test('signing in with Dev CR credentials sets DevPreviewRole.cr synchronously',
        () async {
      final mockSupabase = _MockSupabaseClient();
      final mockAuth = _MockGoTrueClient();
      when(() => mockSupabase.auth).thenReturn(mockAuth);
      when(() => mockAuth.currentUser).thenReturn(null);
      when(() => mockAuth.onAuthStateChange).thenAnswer(
        (_) => const Stream<AuthState>.empty(),
      );
      when(() => mockAuth.signOut()).thenAnswer((_) async {});

      final container = ProviderContainer(
        overrides: [supabaseClientProvider.overrideWithValue(mockSupabase)],
      );
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);
      await repo.signInWithPassword(
        email: devCrEmail,
        password: devCrPassword,
      );

      expect(container.read(devModeProvider), isTrue);
      expect(container.read(devRoleProvider), DevPreviewRole.cr);
      expect(container.read(effectiveUserRolesProvider).value?.isCr, isTrue);

      await repo.signOut();
      expect(container.read(devModeProvider), isFalse);
      expect(container.read(devRoleProvider), DevPreviewRole.student);
    });
  });
}
