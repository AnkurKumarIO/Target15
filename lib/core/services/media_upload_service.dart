import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'file_picker_helper.dart';

final mediaUploadServiceProvider = Provider<MediaUploadService>((ref) {
  return MediaUploadService(
    supabase: ref.watch(supabaseClientProvider),
    isDevMode: ref.watch(devModeProvider),
  );
});

/// Unified media and attachment upload service for campus and community feeds.
class MediaUploadService {
  MediaUploadService({
    required SupabaseClient supabase,
    required bool isDevMode,
  })  : _supabase = supabase,
        _isDevMode = isDevMode;

  final SupabaseClient _supabase;
  final bool _isDevMode;

  static const int maxAttachmentBytes = 15 * 1024 * 1024; // 15 MB

  static const maxPdfBytes = 5 * 1024 * 1024;
  static void validateSize(String name, String mime, int bytes) {
    if ((name.trim().toLowerCase().endsWith('.pdf') ||
            mime.split(';').first.trim().toLowerCase() == 'application/pdf') &&
        bytes > maxPdfBytes) {
      throw UploadIssue.pdfTooLarge;
    }
    if (bytes > maxAttachmentBytes) throw UploadIssue.tooLarge;
  }

  final ImagePicker _imagePicker = ImagePicker();

  /// Opens gallery/photo picker for one or multiple images.
  Future<List<PickedBinaryFile>> pickImages({bool allowMultiple = true}) async {
    final List<XFile> picked;
    if (allowMultiple) {
      picked = await _imagePicker.pickMultiImage(
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );
    } else {
      final single = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      picked = single == null ? const [] : [single];
    }

    final files = <PickedBinaryFile>[];
    for (final xfile in picked) {
      final bytes = await xfile.readAsBytes();
      final mimeType = xfile.mimeType ?? inferMimeTypeFromName(xfile.name);
      files.add(
        PickedBinaryFile(
          name: xfile.name.isEmpty ? 'image.jpg' : xfile.name,
          bytes: bytes,
          mimeType: mimeType,
        ),
      );
    }
    return files;
  }

  /// Opens the gallery video picker and enforces the attachment size limit.
  Future<PickedBinaryFile?> pickVideo() async {
    final video = await _imagePicker.pickVideo(source: ImageSource.gallery);
    if (video == null) return null;

    final sizeBytes = await video.length();
    if (sizeBytes > maxAttachmentBytes) {
      throw UploadIssue.tooLarge;
    }

    final bytes = await video.readAsBytes();
    final filename = video.name.isEmpty ? 'video.mp4' : video.name;
    final inferredMimeType = inferMimeTypeFromName(filename);
    final mimeType = video.mimeType?.startsWith('video/') == true
        ? video.mimeType!
        : inferredMimeType;
    if (!mimeType.startsWith('video/')) {
      throw UploadIssue.unsupportedVideo;
    }

    return PickedBinaryFile(
      name: filename,
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  /// Opens the file picker for document, image, and video attachments.
  Future<List<PickedBinaryFile>> pickFiles({bool allowMultiple = true}) async {
    final files = await pickAttachmentFiles(allowMultiple: allowMultiple);
    for (final file in files) {
      validateSize(file.name, file.mimeType, file.sizeBytes);
    }
    return files;
  }

  /// Uploads raw bytes to the specified Supabase Storage [bucket] and returns
  /// the public URL. In dev bypass mode, returns a base64 `data:` URI.
  Future<String> uploadBytes({
    required Uint8List bytes,
    required String filename,
    required String bucket,
    required String folder,
    String? mimeType,
  }) async {
    final resolvedMime = mimeType ?? inferMimeTypeFromName(filename);

    if (bucket == 'attachments') {
      validateSize(filename, resolvedMime, bytes.length);
    }
    if (_isDevMode) {
      return 'data:$resolvedMime;base64,${base64Encode(bytes)}';
    }

    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) throw StateError('Sign in to upload files.');
    final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final path =
        '$folder/$userId/${DateTime.now().microsecondsSinceEpoch}_$safeName';

    await _supabase.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: resolvedMime,
            upsert: false,
          ),
        );

    return _supabase.storage.from(bucket).getPublicUrl(path);
  }

  /// Uploads an image file and returns its URL.
  Future<String> uploadImage(
    PickedBinaryFile file, {
    String bucket = 'communities',
    String folder = 'images',
  }) {
    return uploadBytes(
      bytes: file.bytes,
      filename: file.name,
      bucket: bucket,
      folder: folder,
      mimeType: file.mimeType,
    );
  }

  /// Uploads a document/attachment and returns a [PostAttachment] descriptor.
  Future<PostAttachment> uploadAttachment(
    PickedBinaryFile file, {
    String bucket = 'attachments',
    String folder = 'files',
  }) async {
    final url = await uploadBytes(
      bytes: file.bytes,
      filename: file.name,
      bucket: bucket,
      folder: folder,
      mimeType: file.mimeType,
    );
    return PostAttachment(
      name: file.name,
      url: url,
      mimeType: file.mimeType,
      sizeBytes: file.sizeBytes,
    );
  }
}
