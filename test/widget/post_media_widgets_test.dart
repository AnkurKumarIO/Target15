import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';

// 1x1 transparent PNG bytes
final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

void main() {
  testWidgets('GroupPostCard renders images, attachments, and links',
      (tester) async {
    final dataUri = 'data:image/png;base64,${base64Encode(_samplePng)}';
    final post = GroupPostModel(
      id: 'gp-1',
      authorId: 'u-1',
      groupType: GroupType.classGroup,
      title: 'OS Notes & Schedule',
      body: 'Read syllabus at https://vnit.ac.in before class.',
      imageUrls: [dataUri],
      attachments: const [
        PostAttachment(
          name: 'OS_Unit1.pdf',
          url: 'https://example.com/os.pdf',
          mimeType: 'application/pdf',
          sizeBytes: 102400,
        ),
        PostAttachment(
          name: 'practice.mp4',
          url: 'https://example.com/practice.mp4',
          mimeType: 'video/mp4',
        ),
      ],
      links: const [
        PostLink(
          url: 'https://drive.google.com/folder',
          label: 'Lecture Slides',
        ),
      ],
      isApproved: true,
      createdAt: DateTime.now(),
      authorName: 'Class Rep',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: GroupPostCard(post: post),
          ),
        ),
      ),
    );

    expect(find.text('OS Notes & Schedule'), findsOneWidget);
    expect(find.text('OS_Unit1.pdf'), findsOneWidget);
    expect(find.text('PDF · 100.0 KB'), findsOneWidget);
    expect(find.byIcon(Icons.video_file_outlined), findsOneWidget);
    expect(find.text('Lecture Slides'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('MediaAttachmentEditor adds link via dialog', (tester) async {
    final links = <PostLink>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => MediaAttachmentEditor(
              images: const [],
              onPickImages: () {},
              onRemoveImage: (_) {},
              links: links,
              onAddLink: (link) => setState(() => links.add(link)),
              onRemoveLink: (i) => setState(() => links.removeAt(i)),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Add Link'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'URL *'),
      'https://forms.gle/test123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title / Label (optional)'),
      'Feedback Form',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(links, hasLength(1));
    expect(find.textContaining('Feedback Form'), findsOneWidget);
  });

  testWidgets('MediaAttachmentEditor exposes optional video picker',
      (tester) async {
    var videoPickerCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaAttachmentEditor(
            images: const [],
            onPickImages: () {},
            onRemoveImage: (_) {},
            onPickVideo: () => videoPickerCalled = true,
          ),
        ),
      ),
    );

    expect(find.text('Add Video'), findsOneWidget);
    await tester.tap(find.text('Add Video'));
    expect(videoPickerCalled, isTrue);
  });
}
