import 'package:college_buddy/features/admin/data/admin_repository.dart';
import 'package:college_buddy/features/admin/presentation/screens/admin_announcements_tab.dart';
import 'package:college_buddy/models/notification_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Repo extends Mock implements AdminRepository {}

void main() {
  test('Admin announcements are read in the inbox', () {
    final item = NotificationModel.fromDatabaseJson({
      'id': 'n1',
      'user_id': 'u1',
      'type': 'admin_announcement',
      'title': 'Admin · Update',
      'body': 'Library open',
      'created_at': '2026-12-14T08:00:00Z',
      'is_read': false,
    });
    expect(item.type, AppNotificationType.adminAnnouncement);
    expect(item.type.toDbValue(), 'admin_announcement');
    expect(item.effectiveRoute, isEmpty);
  });

  testWidgets('Admins can review, edit and confirm a valid announcement',
      (tester) async {
    final repo = _Repo();
    when(() => repo.sendAnnouncement('Update', 'Library open'))
        .thenAnswer((_) async => 2);
    await tester.pumpWidget(ProviderScope(
      overrides: [adminRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(home: Scaffold(body: AdminAnnouncementsTab())),
    ));
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Review announcement');
    expect(find.text('Enter a title'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Update');
    await tester.enterText(find.byType(TextFormField).last, 'Library open');
    await tap('Review announcement');
    await tap('Edit');
    verifyNever(() => repo.sendAnnouncement(any(), any()));
    await tap('Review announcement');
    await tap('Send');
    verify(() => repo.sendAnnouncement('Update', 'Library open')).called(1);
    expect(find.text('Sent to 2 inboxes.'), findsOneWidget);
    expect(find.text('Library open'), findsNothing);
  });
}
