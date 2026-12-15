import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:college_buddy/core/models/post_attachment.dart';

import 'media_download_service.dart';

const MethodChannel _mediaDownloadChannel =
    MethodChannel('college_buddy/media_download');

Future<String> saveMediaFileImpl({
  required String url,
  String? fileName,
  String? mimeType,
}) async {
  final trimmed = url.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError('Cannot download an empty URL.');
  }

  final tempDir = await getTemporaryDirectory();
  final tempFile = File(
    '${tempDir.path}/cb_dl_${DateTime.now().microsecondsSinceEpoch}',
  );

  try {
    String? headerContentType;
    final dataBytes = decodeDataUriBytes(trimmed);
    if (dataBytes != null) {
      await tempFile.writeAsBytes(dataBytes, flush: true);
    } else {
      final uri = Uri.parse(
        (trimmed.startsWith('http://') || trimmed.startsWith('https://'))
            ? trimmed
            : 'https://$trimmed',
      );
      final client = http.Client();
      try {
        final request = http.Request('GET', uri);
        final response =
            await client.send(request).timeout(const Duration(seconds: 45));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException(
            'Download failed with status ${response.statusCode}',
            uri: uri,
          );
        }
        headerContentType = response.headers['content-type'];
        final sink = tempFile.openWrite();
        try {
          await for (final chunk in response.stream) {
            sink.add(chunk);
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
      } finally {
        client.close();
      }
    }

    final resolved = MediaDownloadService.resolveTarget(
      url: trimmed,
      fileName: fileName,
      mimeType: mimeType,
      contentTypeHeader: headerContentType,
    );

    if (Platform.isAndroid) {
      final savedLocation = await _mediaDownloadChannel.invokeMethod<String>(
        'saveToDevice',
        <String, dynamic>{
          'tempPath': tempFile.path,
          'fileName': resolved.fileName,
          'mimeType': resolved.mimeType,
        },
      );
      if (savedLocation == null || savedLocation.isEmpty) {
        throw StateError('Failed to save file on Android.');
      }
      return savedLocation;
    }

    final targetDir = await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    var dest = File('${targetDir.path}${Platform.pathSeparator}${resolved.fileName}');
    if (await dest.exists()) {
      final dot = resolved.fileName.lastIndexOf('.');
      final stem =
          dot > 0 ? resolved.fileName.substring(0, dot) : resolved.fileName;
      final ext = dot > 0 ? resolved.fileName.substring(dot) : '';
      var i = 1;
      while (await dest.exists()) {
        dest = File('${targetDir.path}${Platform.pathSeparator}$stem ($i)$ext');
        i++;
      }
    }

    await tempFile.copy(dest.path);
    return dest.path;
  } finally {
    if (await tempFile.exists()) {
      await tempFile.delete().catchError((_) => tempFile);
    }
  }
}
