import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/services/media_download_service.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/widgets/lf/post_image_carousel.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/domain/group_post_model.dart';
import 'package:college_buddy/features/communities/presentation/widgets/group_post_card.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

// 1x1 transparent PNG bytes
final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

/// Wraps [child] in a [ProviderScope] with Supabase stubbed so that
/// [GroupPostCard] (a ConsumerWidget) can resolve its providers in tests.
Widget _providerWrap(Widget child) {
  final mockSupabase = _MockSupabaseClient();
  final mockAuth = _MockGoTrueClient();
  when(() => mockSupabase.auth).thenReturn(mockAuth);
  when(() => mockAuth.currentUser).thenReturn(null);
  when(() => mockAuth.onAuthStateChange)
      .thenAnswer((_) => const Stream<AuthState>.empty());

  return ProviderScope(
    overrides: [
      supabaseClientProvider.overrideWithValue(mockSupabase),
      devModeProvider.overrideWith((ref) => DevModeNotifier()),
    ],
    child: MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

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

    await tester.pumpWidget(_providerWrap(GroupPostCard(post: post)));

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

  group('MediaDownloadService & icon-only download buttons', () {
    test('resolveTarget infers filename, sanitization, and MIME extension', () {
      final pdf = MediaDownloadService.resolveTarget(
        url: 'https://cdn.example.com/OS_Unit1.pdf',
        fileName: 'OS:Unit/1.pdf',
        mimeType: 'application/pdf',
      );
      expect(pdf.fileName, 'OS_Unit_1.pdf');
      expect(pdf.mimeType, 'application/pdf');

      final video = MediaDownloadService.resolveTarget(
        url: 'https://cdn.example.com/media/lecture%201.mp4?token=abc',
      );
      expect(video.fileName, 'lecture 1.mp4');
      expect(video.mimeType, 'video/mp4');

      final dataImage = MediaDownloadService.resolveTarget(
        url: 'data:image/png;base64,${base64Encode(_samplePng)}',
      );
      expect(dataImage.mimeType, 'image/png');
      expect(dataImage.fileName, endsWith('.png'));
    });

    testWidgets(
        'PDF & video attachments show icon-only download button: tapping icon downloads, tapping row opens',
        (tester) async {
      final downloaded = <Map<String, String?>>[];
      final opened = <String>[];

      MediaDownloadService.debugSaveOverride = ({
        required url,
        fileName,
        mimeType,
      }) async {
        downloaded
            .add({'url': url, 'fileName': fileName, 'mimeType': mimeType});
        return 'Downloads/CollegeBuddy/${fileName ?? 'file'}';
      };
      debugOpenExternalUrlOverride = (_, rawUrl) async {
        opened.add(rawUrl);
      };
      addTearDown(() {
        MediaDownloadService.debugSaveOverride = null;
        debugOpenExternalUrlOverride = null;
      });

      const attachments = [
        PostAttachment(
          name: 'OS_Unit1.pdf',
          url: 'https://example.com/os.pdf',
          mimeType: 'application/pdf',
        ),
        PostAttachment(
          name: 'lab_demo.mp4',
          url: 'https://example.com/lab_demo.mp4',
          mimeType: 'video/mp4',
        ),
      ];

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PostAttachmentsList(attachments: attachments),
          ),
        ),
      );

      // Icon-only: two download icons, zero "Download" text labels.
      expect(find.byIcon(Icons.download_rounded), findsNWidgets(2));
      expect(find.text('Download'), findsNothing);

      // Tapping the PDF download icon downloads without opening external URL.
      await tester.tap(find.byIcon(Icons.download_rounded).first);
      await tester.pumpAndSettle();

      expect(downloaded, [
        {
          'url': 'https://example.com/os.pdf',
          'fileName': 'OS_Unit1.pdf',
          'mimeType': 'application/pdf',
        },
      ]);
      expect(opened, isEmpty);
      expect(
        find.text('Saved to Downloads/CollegeBuddy/OS_Unit1.pdf'),
        findsOneWidget,
      );

      // Tapping the video attachment card opens URL without downloading.
      await tester.tap(find.text('lab_demo.mp4'));
      await tester.pumpAndSettle();

      expect(opened, ['https://example.com/lab_demo.mp4']);
      expect(downloaded, hasLength(1));

      // Tapping the video download icon downloads the video.
      await tester.tap(find.byIcon(Icons.download_rounded).last);
      await tester.pumpAndSettle();

      expect(downloaded, hasLength(2));
      expect(downloaded.last['url'], 'https://example.com/lab_demo.mp4');
    });

    testWidgets(
        'Image gallery & carousel show download icon without opening lightbox, while tapping image opens lightbox',
        (tester) async {
      final downloadedUrls = <String>[];
      final dataUri = 'data:image/png;base64,${base64Encode(_samplePng)}';

      MediaDownloadService.debugSaveOverride = ({
        required url,
        fileName,
        mimeType,
      }) async {
        downloadedUrls.add(url);
        return 'Pictures/CollegeBuddy/image.png';
      };
      addTearDown(() => MediaDownloadService.debugSaveOverride = null);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                PostMediaGallery(imageUrls: [dataUri]),
                Expanded(child: PostImageCarousel(imageUrls: [dataUri])),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.download_rounded), findsNWidgets(2));
      expect(find.text('Download'), findsNothing);

      // Tapping download icon on PostMediaGallery downloads without opening Dialog.
      await tester.tap(find.byIcon(Icons.download_rounded).first);
      await tester.pumpAndSettle();

      expect(downloadedUrls, [dataUri]);
      expect(find.byType(Dialog), findsNothing);
      expect(
        find.text('Saved to Pictures/CollegeBuddy/image.png'),
        findsOneWidget,
      );

      // Tapping image itself opens lightbox, which also has a download icon.
      await tester.tap(find.byType(SmartPostImage).first);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byIcon(Icons.download_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Shows error SnackBar if download fails', (tester) async {
      MediaDownloadService.debugSaveOverride = ({
        required url,
        fileName,
        mimeType,
      }) async {
        throw Exception('network error');
      };
      addTearDown(() => MediaDownloadService.debugSaveOverride = null);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PostAttachmentsList(
              attachments: [
                PostAttachment(
                  name: 'notes.pdf',
                  url: 'https://example.com/notes.pdf',
                  mimeType: 'application/pdf',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.download_rounded));
      await tester.pumpAndSettle();

      expect(
        find.text('Could not download file. Please try again.'),
        findsOneWidget,
      );
    });
  });
}
