import 'dart:convert';
import 'dart:typed_data';

/// Represents an uploaded file attachment (documents, images, or videos)
/// attached to a campus or community post.
class PostAttachment {
  const PostAttachment({
    required this.name,
    required this.url,
    this.mimeType,
    this.sizeBytes,
  });

  final String name;
  final String url;
  final String? mimeType;
  final int? sizeBytes;

  String get extension {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  bool get isImage {
    if (mimeType != null && mimeType!.startsWith('image/')) return true;
    return const {'jpg', 'jpeg', 'png', 'webp', 'gif', 'heic'}
        .contains(extension);
  }

  bool get isVideo {
    if (mimeType != null && mimeType!.startsWith('video/')) return true;
    return const {'mp4', 'mov', 'webm', '3gp', 'm4v', 'avi'}
        .contains(extension);
  }

  bool get isPdf =>
      mimeType == 'application/pdf' || extension == 'pdf';

  String get formattedSize {
    final bytes = sizeBytes;
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  factory PostAttachment.fromJson(Map<String, dynamic> json) {
    return PostAttachment(
      name: (json['name'] as String?) ?? 'Attachment',
      url: (json['url'] as String?) ?? '',
      mimeType: json['mime_type'] as String?,
      sizeBytes: (json['size_bytes'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'url': url,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
    };
  }

  static List<PostAttachment> parseList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PostAttachment.fromJson)
        .where((a) => a.url.isNotEmpty)
        .toList();
  }
}

/// Represents an external link (registration form, drive folder, syllabus, meeting link)
/// attached to a post.
class PostLink {
  const PostLink({
    required this.url,
    this.label,
  });

  final String url;
  final String? label;

  /// Ensures the URL has a scheme so `url_launcher` can open it safely.
  String get normalizedUrl {
    final trimmed = url.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }

  String get displayTitle {
    if (label != null && label!.trim().isNotEmpty) return label!.trim();
    final uri = Uri.tryParse(normalizedUrl);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host.replaceFirst('www.', '');
    }
    return url;
  }

  String get hostLabel {
    final uri = Uri.tryParse(normalizedUrl);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host.replaceFirst('www.', '');
    }
    return normalizedUrl;
  }

  factory PostLink.fromJson(Map<String, dynamic> json) {
    return PostLink(
      url: (json['url'] as String?) ?? '',
      label: json['label'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'url': normalizedUrl,
      if (label != null && label!.trim().isNotEmpty) 'label': label!.trim(),
    };
  }

  static List<PostLink> parseList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(PostLink.fromJson)
        .where((l) => l.url.trim().isNotEmpty)
        .toList();
  }
}

/// Decodes a `data:<mime>;base64,<payload>` URI into raw bytes when rendering
/// local dev-mode previews. Returns null if [url] is not a base64 data URI.
Uint8List? decodeDataUriBytes(String url) {
  if (!url.startsWith('data:')) return null;
  final commaIdx = url.indexOf(',');
  if (commaIdx < 0) return null;
  try {
    return base64Decode(url.substring(commaIdx + 1));
  } catch (_) {
    return null;
  }
}

/// Infers a standard MIME type from [filename] extension.
String inferMimeTypeFromName(String filename) {
  final dot = filename.lastIndexOf('.');
  final ext = (dot >= 0 && dot < filename.length - 1)
      ? filename.substring(dot + 1).toLowerCase()
      : '';
  switch (ext) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    case 'gif':
      return 'image/gif';
    case 'heic':
      return 'image/heic';
    case 'mp4':
      return 'video/mp4';
    case 'mov':
      return 'video/quicktime';
    case 'webm':
      return 'video/webm';
    case '3gp':
      return 'video/3gpp';
    case 'm4v':
      return 'video/x-m4v';
    case 'avi':
      return 'video/x-msvideo';
    case 'pdf':
      return 'application/pdf';
    case 'txt':
      return 'text/plain';
    case 'csv':
      return 'text/csv';
    case 'doc':
      return 'application/msword';
    case 'docx':
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    case 'xls':
      return 'application/vnd.ms-excel';
    case 'xlsx':
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    case 'ppt':
      return 'application/vnd.ms-powerpoint';
    case 'pptx':
      return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    case 'zip':
      return 'application/zip';
    default:
      return 'application/octet-stream';
  }
}

/// Extracts the MIME type from a `data:<mime>;base64,...` URI if present.
String? inferMimeTypeFromDataUri(String url) {
  if (!url.startsWith('data:')) return null;
  final headerEnd = url.indexOf(',');
  if (headerEnd <= 5) return null;
  final header = url.substring(5, headerEnd);
  final semi = header.indexOf(';');
  final mime = (semi >= 0 ? header.substring(0, semi) : header).trim();
  return mime.isEmpty ? null : mime.toLowerCase();
}

/// Maps a standard [mimeType] back to a clean lowercase file extension.
String? inferExtensionFromMimeType(String? mimeType) {
  if (mimeType == null || mimeType.trim().isEmpty) return null;
  final normalized = mimeType.split(';').first.trim().toLowerCase();
  switch (normalized) {
    case 'image/jpeg':
    case 'image/jpg':
      return 'jpg';
    case 'image/png':
      return 'png';
    case 'image/webp':
      return 'webp';
    case 'image/gif':
      return 'gif';
    case 'image/heic':
      return 'heic';
    case 'video/mp4':
      return 'mp4';
    case 'video/quicktime':
      return 'mov';
    case 'video/webm':
      return 'webm';
    case 'video/3gpp':
      return '3gp';
    case 'video/x-m4v':
      return 'm4v';
    case 'video/x-msvideo':
      return 'avi';
    case 'application/pdf':
      return 'pdf';
    case 'text/plain':
      return 'txt';
    case 'text/csv':
      return 'csv';
    case 'application/msword':
      return 'doc';
    case 'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
      return 'docx';
    case 'application/vnd.ms-excel':
      return 'xls';
    case 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet':
      return 'xlsx';
    case 'application/vnd.ms-powerpoint':
      return 'ppt';
    case 'application/vnd.openxmlformats-officedocument.presentationml.presentation':
      return 'pptx';
    case 'application/zip':
      return 'zip';
    default:
      return null;
  }
}
