import 'package:college_buddy/core/services/attachment_access.dart';
import 'package:college_buddy/core/services/media_upload_service.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:flutter_test/flutter_test.dart';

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
  });
}
