import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'file_picker_helper.dart';

const MethodChannel _androidFilePickerChannel =
    MethodChannel('college_buddy/file_picker');

/// Picks documents, PDFs, images, or videos on non-web platforms.
///
/// On Android, launches the system document picker (`ACTION_OPEN_DOCUMENT`) so
/// users can browse PDFs and documents instead of being forced into Google Photos.
Future<List<PickedBinaryFile>> pickAttachmentFilesImpl({
  bool allowMultiple = true,
}) async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    return _pickWithAndroidDocumentPicker(allowMultiple: allowMultiple);
  }
  return _pickWithImagePicker(allowMultiple: allowMultiple);
}

Future<List<PickedBinaryFile>> _pickWithAndroidDocumentPicker({
  required bool allowMultiple,
}) async {
  final rawList = await _androidFilePickerChannel.invokeListMethod<dynamic>(
    'pickFiles',
    {'allowMultiple': allowMultiple},
  );
  if (rawList == null || rawList.isEmpty) {
    return const [];
  }

  final files = <PickedBinaryFile>[];
  for (final item in rawList) {
    if (item is! Map) continue;
    final name = (item['name'] as String?)?.trim();
    final resolvedName =
        (name == null || name.isEmpty) ? 'attachment' : name;
    final bytes = switch (item['bytes']) {
      Uint8List data => data,
      List<int> data => Uint8List.fromList(data),
      _ => Uint8List(0),
    };
    final rawMime = (item['mimeType'] as String?)?.trim() ?? '';
    final mimeType =
        (rawMime.isEmpty || rawMime == 'application/octet-stream')
            ? inferMimeTypeFromName(resolvedName)
            : rawMime;
    final rawSize = item['sizeBytes'];
    final sizeBytes = rawSize is int ? rawSize : bytes.length;

    files.add(
      PickedBinaryFile(
        name: resolvedName,
        bytes: bytes,
        mimeType: mimeType,
        sizeBytes: sizeBytes,
      ),
    );
  }
  return files;
}

Future<List<PickedBinaryFile>> _pickWithImagePicker({
  required bool allowMultiple,
}) async {
  final picker = ImagePicker();
  final picked = allowMultiple
      ? await picker.pickMultipleMedia()
      : <XFile>[
          if (await picker.pickMedia() case final single?) single,
        ];

  final files = <PickedBinaryFile>[];
  for (final xfile in picked) {
    final bytes = await xfile.readAsBytes();
    final mimeType = xfile.mimeType ?? inferMimeTypeFromName(xfile.name);
    files.add(
      PickedBinaryFile(
        name: xfile.name,
        bytes: bytes,
        mimeType: mimeType,
      ),
    );
  }
  return files;
}
