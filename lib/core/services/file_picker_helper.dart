import 'dart:typed_data';

import 'file_picker_helper_stub.dart'
    if (dart.library.js_interop) 'file_picker_helper_web.dart' as impl;

/// In-memory representation of a file or image chosen by the user.
class PickedBinaryFile {
  const PickedBinaryFile({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  final String name;
  final Uint8List bytes;
  final String mimeType;

  int get sizeBytes => bytes.length;
}

/// Opens a platform file picker for documents/attachments (PDF, Office docs, CSV, ZIP, images).
Future<List<PickedBinaryFile>> pickAttachmentFiles({
  bool allowMultiple = true,
}) =>
    impl.pickAttachmentFilesImpl(allowMultiple: allowMultiple);
