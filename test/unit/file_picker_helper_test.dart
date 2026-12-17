import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/services/file_picker_helper.dart';
import 'package:college_buddy/core/services/media_upload_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('college_buddy/file_picker');

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('Android document picker returns PDF with inferred MIME type', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    MethodCall? capturedCall;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      capturedCall = call;
      return [
        {
          'name': 'exam_timetable.pdf',
          'bytes': Uint8List.fromList([1, 2, 3, 4]),
          'mimeType': 'application/octet-stream',
          'sizeBytes': 4,
        },
      ];
    });

    final picked = await pickAttachmentFiles(allowMultiple: true);
    expect(capturedCall?.method, 'pickFiles');
    expect(capturedCall?.arguments, {'allowMultiple': true});
    expect(picked, hasLength(1));
    expect(picked.first.name, 'exam_timetable.pdf');
    expect(picked.first.mimeType, 'application/pdf');
    expect(picked.first.sizeBytes, 4);
  });

  test('Android document picker preserves oversize metadata for validation',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const tooBig = MediaUploadService.maxPdfBytes + 1024;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      return [
        {
          'name': 'syllabus.pdf',
          'bytes': Uint8List(0),
          'mimeType': 'application/pdf',
          'sizeBytes': tooBig,
        },
      ];
    });

    final picked = await pickAttachmentFiles(allowMultiple: false);
    expect(picked, hasLength(1));
    expect(picked.first.sizeBytes, tooBig);
    expect(
      () => MediaUploadService.validateSize(
        picked.first.name,
        picked.first.mimeType,
        picked.first.sizeBytes,
      ),
      throwsA(UploadIssue.pdfTooLarge),
    );
  });

  test('Android document picker returns empty list when cancelled', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => <dynamic>[]);

    final picked = await pickAttachmentFiles();
    expect(picked, isEmpty);
  });
}
