import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/posts/post_as_field.dart';
import 'package:college_buddy/features/posts/post_author.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final row = {
    'id': 'post',
    'author_id': 'author',
    'created_at': '2026-12-12T00:00:00Z',
    'group_type': 'class',
    'body': 'Notice',
    'author_name': 'Test Student',
    'author_role': 'ACR',
    'author_context': 'CSE · Year 3',
  };
  test('live post reads attribution without joins and never submits a name',
      () {
    final post = GroupPostModel.fromJson(row);
    expect(post.authorName, 'Test Student');
    expect(post.authorRole, 'ACR');
    expect(post.authorContext, 'CSE · Year 3');
    expect(post.toInsertJson()['author_role'], 'ACR');
    expect(post.toInsertJson().containsKey('author_name'), isFalse);
  });
  test('campus editing preserves attribution without overwriting it', () {
    final post = CampusPostModel.fromJson({
      ...row,
      'author_role': 'Council Member',
      'profiles': {'full_name': 'Changed'}
    });
    final edit = post.copyWith(title: 'Revision');
    expect(edit.authorName, 'Test Student');
    expect(edit.authorRole, 'Council Member');
    expect(edit.toUpdateJson().containsKey('author_role'), isFalse);
    expect(edit.toUpdateJson().containsKey('author_name'), isFalse);
  });
  testWidgets('long bylines wrap and legacy posts do not invent roles',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(
            body: SizedBox(
                width: 160,
                child: Column(children: [
                  PostAuthor(
                      name: 'Student With A Long Name',
                      role: 'Department · Technical Secretary',
                      scope: 'CSE'),
                  PostAuthor(name: 'Former representative', role: null),
                ])))));
    expect(find.text('Department · Technical Secretary'), findsOneWidget);
    expect(find.text('Former representative'), findsOneWidget);
    expect(find.text('CR'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('only eligible roles are offered and selection resets with scope',
      (tester) async {
    final form = GlobalKey<FormState>();
    String? role;
    const PostingTarget general = (channel: 'campus', scope: null);
    const PostingTarget club = (channel: 'campus', scope: 'music');
    final target = ValueNotifier<PostingTarget>(general);
    addTearDown(target.dispose);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          postingRolesProvider(general)
              .overrideWith((ref) async => ['Council Member', 'Student']),
          postingRolesProvider(club).overrideWith((ref) async => ['Club Head']),
        ],
        child: MaterialApp(
            home: Scaffold(
                body: Form(
                    key: form,
                    child: ValueListenableBuilder(
                        valueListenable: target,
                        builder: (_, value, child) => PostAsField(
                            target: value,
                            busy: false,
                            onSaved: (v) => role = v)))))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Council Member'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student').last);
    await tester.pumpAndSettle();
    form.currentState!.save();
    expect(role, 'Student');
    target.value = club;
    await tester.pumpAndSettle();
    expect(find.text('Posting as Club Head'), findsOneWidget);
    expect(find.text('Post as'), findsNothing);
    form.currentState!.save();
    expect(role, 'Club Head');
  });
}
