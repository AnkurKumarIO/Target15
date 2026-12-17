import 'dart:typed_data';

import 'package:college_buddy/core/services/attachment_access.dart';
import 'package:college_buddy/core/services/file_picker_helper.dart';
import 'package:college_buddy/core/services/media_upload_service.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

void main() {
  const project = 'https://test.supabase.co';
  const path = 'group_class/user-1/123_notes.pdf';
  const url = '$project${AttachmentAccess.prefix}$path';
  test('Sign only current-project attachment URLs', () {
    expect(AttachmentAccess.objectPath(url, project), path);
    expect(
        AttachmentAccess.objectPath(url, 'https://other.supabase.co'), isNull);
    expect(
        AttachmentAccess.objectPath(
            url.replaceFirst('attachments', 'posters'), project),
        isNull);
    expect(() => AttachmentAccess.objectPath('$url%2Fother', project),
        throwsFormatException);
  });
  test('PDF limit at both filename and MIME boundaries', () {
    const max = MediaUploadService.maxPdfBytes;
    MediaUploadService.validateSize('notes.pdf', 'application/pdf', max);
    MediaUploadService.validateSize('clip.mp4', 'video/mp4', max + 1);
    expect(
        () => MediaUploadService.validateSize(
            'a.PDF', 'application/octet-stream', max + 1),
        throwsA(UploadIssue.pdfTooLarge));
    expect(
        () => MediaUploadService.validateSize('a', 'application/pdf', max + 1),
        throwsA(UploadIssue.pdfTooLarge));
    expect(
        () => MediaUploadService.validateSize(
            'a', 'application/x-pdf; charset=utf-8', max + 1),
        throwsA(UploadIssue.pdfTooLarge));
  });

  test('normalizeMimeType and sanitizeFilename handle Android PDF quirks', () {
    expect(
      MediaUploadService.normalizeMimeType(
          'application/pdf; charset=binary', 'notes.pdf'),
      'application/pdf',
    );
    expect(
      MediaUploadService.normalizeMimeType('application/x-pdf', 'notes'),
      'application/pdf',
    );
    expect(
      MediaUploadService.normalizeMimeType(
          'application/octet-stream', 'Circular.PDF'),
      'application/pdf',
    );
    expect(
      MediaUploadService.sanitizeFilename('Exam Notice', 'application/pdf'),
      'Exam_Notice.pdf',
    );
    expect(
      MediaUploadService.sanitizeFilename('', 'application/pdf'),
      'attachment.pdf',
    );
    expect(
      MediaUploadService.sanitizeFilename('सूचना.pdf', 'application/pdf'),
      '_____.pdf',
    );
  });

  test('uploadAttachment rejects empty bytes and normalizes valid PDFs',
      () async {
    final service = MediaUploadService(
      supabase: _MockSupabaseClient(),
      isDevMode: true,
    );

    await expectLater(
      service.uploadAttachment(
        PickedBinaryFile(
          name: 'empty.pdf',
          bytes: Uint8List(0),
          mimeType: 'application/pdf',
        ),
        folder: 'group_department',
      ),
      throwsA(UploadIssue.unreadable),
    );

    final uploaded = await service.uploadAttachment(
      PickedBinaryFile(
        name: 'Dept Circular',
        bytes: Uint8List.fromList([37, 80, 68, 70]),
        mimeType: 'application/x-pdf; charset=utf-8',
      ),
      folder: 'group_department',
    );
    expect(uploaded.name, 'Dept_Circular.pdf');
    expect(uploaded.mimeType, 'application/pdf');
    expect(uploaded.url, startsWith('data:application/pdf;base64,'));
  });

  test('AppErrorHandler exposes clear StorageException messages', () {
    expect(
      AppErrorHandler.message(
        const StorageException('Forbidden', statusCode: '403'),
        'fallback',
      ),
      contains('5 MB'),
    );
    expect(
      AppErrorHandler.message(
        const StorageException('Unsupported', statusCode: '415'),
        'fallback',
      ),
      'This file format is not supported.',
    );
    expect(
      AppErrorHandler.message(UploadIssue.unreadable, 'fallback'),
      contains('Could not read'),
    );
  });
}
