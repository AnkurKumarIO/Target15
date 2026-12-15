import 'package:flutter/foundation.dart';
import 'package:college_buddy/core/models/post_attachment.dart';

import 'media_download_service_io.dart'
    if (dart.library.js_interop) 'media_download_service_web.dart' as impl;

/// Resolved metadata for a media/document download.
class ResolvedDownloadTarget {
  const ResolvedDownloadTarget({
    required this.fileName,
    required this.mimeType,
  });

  final String fileName;
  final String mimeType;
}

/// Downloads images, PDFs, videos, or documents and saves them to the user's
/// device storage (Pictures / Movies / Downloads via Android MediaStore,
/// local Downloads folder on desktop, or browser download on web).
class MediaDownloadService {
  const MediaDownloadService._();

  /// Optional test hook to intercept actual HTTP/platform saves in widget tests.
  @visibleForTesting
  static Future<String> Function({
    required String url,
    String? fileName,
    String? mimeType,
  })? debugSaveOverride;

  static Future<String> saveFile({
    required String url,
    String? fileName,
    String? mimeType,
  }) {
    final override = debugSaveOverride;
    if (override != null) {
      return override(
        url: url,
        fileName: fileName,
        mimeType: mimeType,
      );
    }
    return impl.saveMediaFileImpl(
      url: url,
      fileName: fileName,
      mimeType: mimeType,
    );
  }

  /// Derives a sanitized file name (with extension) and MIME type from
  /// explicit metadata, URL path, or response headers.
  static ResolvedDownloadTarget resolveTarget({
    required String url,
    String? fileName,
    String? mimeType,
    String? contentTypeHeader,
  }) {
    final dataUriMime = inferMimeTypeFromDataUri(url);
    final headerMime = contentTypeHeader?.split(';').first.trim().toLowerCase();

    var candidateName = (fileName ?? '').trim();
    if (candidateName.isEmpty && !url.startsWith('data:')) {
      final uri = Uri.tryParse(url.trim());
      if (uri != null && uri.pathSegments.isNotEmpty) {
        final last = Uri.decodeComponent(uri.pathSegments.last).trim();
        if (last.isNotEmpty && !last.contains('/')) {
          candidateName = last;
        }
      }
    }

    var resolvedMime = (mimeType ?? '').trim().toLowerCase();
    if (resolvedMime.isEmpty || resolvedMime == 'application/octet-stream') {
      if (dataUriMime != null && dataUriMime.isNotEmpty) {
        resolvedMime = dataUriMime;
      } else if (headerMime != null &&
          headerMime.isNotEmpty &&
          headerMime != 'application/octet-stream') {
        resolvedMime = headerMime;
      } else if (candidateName.contains('.')) {
        resolvedMime = inferMimeTypeFromName(candidateName);
      } else {
        resolvedMime = 'application/octet-stream';
      }
    }

    if (candidateName.isEmpty) {
      final prefix = resolvedMime.startsWith('image/')
          ? 'image'
          : resolvedMime.startsWith('video/')
              ? 'video'
              : resolvedMime == 'application/pdf'
                  ? 'document'
                  : 'file';
      candidateName = '${prefix}_${DateTime.now().millisecondsSinceEpoch}';
    }

    var safeName = candidateName
        .replaceAll(RegExp(r'[/\\:*?"<>|]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (safeName.isEmpty) {
      safeName = 'download_${DateTime.now().millisecondsSinceEpoch}';
    }

    final hasExtension =
        safeName.contains('.') && !safeName.endsWith('.') && !safeName.startsWith('.');
    if (!hasExtension) {
      final ext = inferExtensionFromMimeType(resolvedMime);
      if (ext != null && ext.isNotEmpty) {
        safeName = '$safeName.$ext';
      }
    }

    if (resolvedMime == 'application/octet-stream' && safeName.contains('.')) {
      resolvedMime = inferMimeTypeFromName(safeName);
    }

    return ResolvedDownloadTarget(
      fileName: safeName,
      mimeType: resolvedMime,
    );
  }
}
