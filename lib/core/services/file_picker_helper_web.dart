import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:web/web.dart' as web;
import 'file_picker_helper.dart';

/// Web implementation using an HTML `<input type="file">` so users can attach
/// PDFs, Word/PowerPoint/Excel files, text/CSV, ZIPs, and images directly.
Future<List<PickedBinaryFile>> pickAttachmentFilesImpl({
  bool allowMultiple = true,
}) async {
  final input = web.document.createElement('input') as web.HTMLInputElement
    ..type = 'file'
    ..multiple = allowMultiple
    ..accept =
        '.pdf,.doc,.docx,.ppt,.pptx,.xls,.xlsx,.txt,.csv,.zip,image/*';

  final completer = Completer<List<PickedBinaryFile>>();

  late JSFunction onChange;
  late JSFunction onCancel;

  void cleanup() {
    input.removeEventListener('change', onChange);
    input.removeEventListener('cancel', onCancel);
    input.remove();
  }

  Future<void> handleChange() async {
    try {
      final fileList = input.files;
      if (fileList == null || fileList.length == 0) {
        if (!completer.isCompleted) completer.complete(const []);
        return;
      }

      final result = <PickedBinaryFile>[];
      for (var i = 0; i < fileList.length; i++) {
        final file = fileList.item(i);
        if (file == null) continue;
        final buffer = await file.arrayBuffer().toDart;
        final bytes = Uint8List.view(buffer.toDart);
        final mimeType = file.type.isNotEmpty
            ? file.type
            : inferMimeTypeFromName(file.name);
        result.add(
          PickedBinaryFile(
            name: file.name,
            bytes: bytes,
            mimeType: mimeType,
          ),
        );
      }
      if (!completer.isCompleted) completer.complete(result);
    } catch (e) {
      if (!completer.isCompleted) completer.completeError(e);
    } finally {
      cleanup();
    }
  }
  onChange = ((web.Event _) {
    unawaited(handleChange());
  }).toJS;

  onCancel = ((web.Event _) {
    if (!completer.isCompleted) completer.complete(const []);
    cleanup();
  }).toJS;

  input.addEventListener('change', onChange);
  input.addEventListener('cancel', onCancel);
  input.click();

  return completer.future;
}
