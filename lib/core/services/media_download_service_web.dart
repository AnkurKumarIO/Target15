import 'dart:js_interop';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;
import 'package:college_buddy/core/models/post_attachment.dart';

import 'media_download_service.dart';

Future<String> saveMediaFileImpl({
  required String url,
  String? fileName,
  String? mimeType,
}) async {
  final trimmed = url.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError('Cannot download an empty URL.');
  }

  Uint8List bytes;
  String? headerContentType;
  final dataBytes = decodeDataUriBytes(trimmed);
  if (dataBytes != null) {
    bytes = dataBytes;
  } else {
    final normalized =
        (trimmed.startsWith('http://') || trimmed.startsWith('https://'))
            ? trimmed
            : 'https://$trimmed';
    final response = await http
        .get(Uri.parse(normalized))
        .timeout(const Duration(seconds: 45));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Download failed with status ${response.statusCode}');
    }
    headerContentType = response.headers['content-type'];
    bytes = response.bodyBytes;
  }

  final resolved = MediaDownloadService.resolveTarget(
    url: trimmed,
    fileName: fileName,
    mimeType: mimeType,
    contentTypeHeader: headerContentType,
  );

  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: resolved.mimeType),
  );
  final objectUrl = web.URL.createObjectURL(blob);
  try {
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = objectUrl
      ..download = resolved.fileName
      ..style.display = 'none';
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
  } finally {
    web.URL.revokeObjectURL(objectUrl);
  }

  return resolved.fileName;
}
