import 'dart:typed_data';

import 'file_picker_helper_stub.dart'
    if (dart.library.js_interop) 'file_picker_helper_web.dart' as impl;

/// In-memory representation of a file or image chosen by the user.
class PickedBinaryFile {
  const PickedBinaryFile({
    required this.name,
    required this.bytes,
    required this.mimeType,
    int? sizeBytes,
  }) : _sizeBytes = sizeBytes;

  final String name;
  final Uint8List bytes;
  final String mimeType;
  final int? _sizeBytes;

  int get sizeBytes => _sizeBytes ?? bytes.length;
}

/// Opens a platform file picker for documents, images, and video attachments.
Future<List<PickedBinaryFile>> pickAttachmentFiles({
  bool allowMultiple = true,
}) =>
    impl.pickAttachmentFilesImpl(allowMultiple: allowMultiple);
