import 'package:image_picker/image_picker.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'file_picker_helper.dart';

/// Fallback file picker on non-web targets using `image_picker` media selection.
Future<List<PickedBinaryFile>> pickAttachmentFilesImpl({
  bool allowMultiple = true,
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
