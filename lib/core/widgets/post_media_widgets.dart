import '../env/app_env.dart';
import '../supabase/supabase_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/attachment_access.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/services/file_picker_helper.dart';
import 'package:college_buddy/core/services/media_download_service.dart';

/// Optional test hook to intercept external URL launches in widget tests.
@visibleForTesting
Future<void> Function(BuildContext context, String rawUrl)?
    debugOpenExternalUrlOverride;

/// Launches an external HTTP/HTTPS/data URL safely and surfaces an error snackbar
/// if the platform cannot open it.
Future<void> openExternalUrl(BuildContext context, String rawUrl) async {
  final override = debugOpenExternalUrlOverride;
  if (override != null) {
    return override(context, rawUrl);
  }
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return;

  final normalized = (trimmed.startsWith('http://') ||
          trimmed.startsWith('https://') ||
          trimmed.startsWith('data:'))
      ? trimmed
      : 'https://$trimmed';

  final uri = Uri.tryParse(normalized);
  if (uri == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid link URL')),
      );
    }
    return;
  }

  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link.')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppErrorHandler.message(e,
                'We couldn’t open this link. Check the address or try another app.'))),
      );
    }
  }
}

final _privateImage =
    FutureProvider.autoDispose.family<Uint8List, String>((ref, path) {
  final uid = ref.watch(currentUserProvider)?.id;
  if (uid == null) throw StateError('Sign in to view this image.');
  return ref
      .watch(supabaseClientProvider)
      .storage
      .from('attachments')
      .download(path);
});

/// Renders either an HTTP(S) network image or an in-memory base64 `data:` URI
/// (used in Dev Bypass mode).
class SmartPostImage extends StatelessWidget {
  const SmartPostImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.errorWidget,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? errorWidget;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fallback = errorWidget ??
        Container(
          width: width,
          height: height,
          color: AppColors.adaptiveBorder(brightness),
          child: Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: AppColors.adaptiveTextMuted(brightness),
            ),
          ),
        );

    final dataBytes = decodeDataUriBytes(url);
    if (dataBytes != null) {
      return Image.memory(
        dataBytes,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }

    String? key;
    try {
      key = AttachmentAccess.objectPath(url, AppEnv.supabaseUrl);
    } on FormatException {
      return fallback;
    }
    final path = key;
    if (path != null) {
      return Consumer(
          builder: (context, ref, _) => ref.watch(_privateImage(path)).when(
                skipLoadingOnReload: false,
                data: (bytes) => Image.memory(bytes,
                    width: width,
                    height: height,
                    fit: fit,
                    errorBuilder: (_, __, ___) => fallback),
                error: (_, __) => fallback,
                loading: () => SizedBox(
                    width: width,
                    height: height,
                    child: const Center(
                        child: CircularProgressIndicator(
                            semanticsLabel: 'Loading image'))),
              ));
    }
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}

/// Opens a full-screen zoomable lightbox for viewing post posters and photos.
void showImageLightbox(
  BuildContext context,
  List<String> imageUrls, {
  int initialIndex = 0,
}) {
  if (imageUrls.isEmpty) return;
  showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (dialogContext) => _ImageLightboxDialog(
      imageUrls: imageUrls,
      initialIndex: initialIndex,
    ),
  );
}

class _ImageLightboxDialog extends StatefulWidget {
  const _ImageLightboxDialog({
    required this.imageUrls,
    required this.initialIndex,
  });

  final List<String> imageUrls;
  final int initialIndex;

  @override
  State<_ImageLightboxDialog> createState() => _ImageLightboxDialogState();
}

class _ImageLightboxDialogState extends State<_ImageLightboxDialog> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.imageUrls.length,
            onPageChanged: (i) => setState(() => _currentIndex = i),
            itemBuilder: (context, index) => InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(
                child: SmartPostImage(
                  url: widget.imageUrls[index],
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: SafeArea(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MediaDownloadButton.overlay(
                    url: widget.imageUrls[_currentIndex],
                    iconSize: 20,
                    overlayPadding: 8,
                    borderRadius: 20,
                  ),
                  AppSpacing.gapW8,
                  IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: AppColors.white,
                    ),
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
          if (widget.imageUrls.length > 1)
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_currentIndex + 1} / ${widget.imageUrls.length}',
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Renders body text with inline `http://`, `https://`, and `www.` URLs
/// automatically highlighted and tappable.
class LinkifiedText extends StatefulWidget {
  const LinkifiedText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  State<LinkifiedText> createState() => _LinkifiedTextState();
}

class _LinkifiedTextState extends State<LinkifiedText> {
  static final RegExp _urlRegex = RegExp(
    r'((?:https?:\/\/|www\.)[^\s<>()]+)',
    caseSensitive: false,
  );

  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final baseStyle = widget.style ??
        TextStyle(
          fontSize: 14,
          color: AppColors.adaptiveTextSecondary(brightness),
          height: 1.5,
        );

    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in _urlRegex.allMatches(widget.text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(
          text: widget.text.substring(cursor, match.start),
          style: baseStyle,
        ));
      }

      var matched = match.group(0)!;
      // Strip trailing punctuation like '.' or ',' at end of sentence
      var trailing = '';
      while (matched.isNotEmpty &&
          '.,;:!?'.contains(matched[matched.length - 1])) {
        trailing = matched[matched.length - 1] + trailing;
        matched = matched.substring(0, matched.length - 1);
      }

      if (matched.isNotEmpty) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => openExternalUrl(context, matched);
        _recognizers.add(recognizer);

        spans.add(
          TextSpan(
            text: matched,
            style: baseStyle.copyWith(
              color: infoColor,
              decoration: TextDecoration.underline,
              decorationColor: infoColor,
            ),
            recognizer: recognizer,
          ),
        );
      }

      if (trailing.isNotEmpty) {
        spans.add(TextSpan(text: trailing, style: baseStyle));
      }

      cursor = match.end;
    }

    if (cursor < widget.text.length) {
      spans.add(TextSpan(
        text: widget.text.substring(cursor),
        style: baseStyle,
      ));
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: widget.maxLines,
      overflow: widget.overflow ?? TextOverflow.clip,
    );
  }
}

/// Renders one or more post images as a hero banner (single image) or horizontal
/// gallery (multiple images) with tap-to-zoom lightbox support.
class PostMediaGallery extends StatelessWidget {
  const PostMediaGallery({
    super.key,
    required this.imageUrls,
    this.singleHeight = 190,
  });

  final List<String> imageUrls;
  final double singleHeight;

  @override
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) return const SizedBox.shrink();

    if (imageUrls.length == 1) {
      return GestureDetector(
        onTap: () => showImageLightbox(context, imageUrls, initialIndex: 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: Stack(
            children: [
              SmartPostImage(
                url: imageUrls.first,
                width: double.infinity,
                height: singleHeight,
                fit: BoxFit.cover,
              ),
              Positioned(
                right: 8,
                bottom: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MediaDownloadButton.overlay(url: imageUrls.first),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.zoom_out_map,
                        size: 14,
                        color: AppColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 170,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: imageUrls.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) => GestureDetector(
          onTap: () => showImageLightbox(context, imageUrls, initialIndex: i),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Stack(
              children: [
                SmartPostImage(
                  url: imageUrls[i],
                  width: 220,
                  height: 170,
                  fit: BoxFit.cover,
                ),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: MediaDownloadButton.overlay(url: imageUrls[i]),
                ),
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${i + 1}/${imageUrls.length}',
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Renders attached documents, images, and videos as tappable open cards.
class PostAttachmentsList extends StatelessWidget {
  const PostAttachmentsList({
    super.key,
    required this.attachments,
    this.trailing,
  });

  final Widget Function(PostAttachment)? trailing;
  final List<PostAttachment> attachments;

  IconData _iconFor(PostAttachment attachment) {
    if (attachment.isPdf) return Icons.picture_as_pdf_outlined;
    if (attachment.isImage) return Icons.image_outlined;
    if (attachment.isVideo) return Icons.video_file_outlined;
    switch (attachment.extension) {
      case 'doc':
      case 'docx':
      case 'txt':
        return Icons.description_outlined;
      case 'xls':
      case 'xlsx':
      case 'csv':
        return Icons.table_chart_outlined;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow_outlined;
      case 'zip':
        return Icons.folder_zip_outlined;
      default:
        return Icons.attach_file;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: attachments.map((attachment) {
        final sizeText = attachment.formattedSize;
        final extLabel = attachment.extension.toUpperCase();
        final subtitleParts = [
          if (extLabel.isNotEmpty) extLabel,
          if (sizeText.isNotEmpty) sizeText,
        ];

        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: InkWell(
            onTap: () async {
              try {
                final url = await AttachmentAccess.resolve(attachment.url);
                if (context.mounted) await openExternalUrl(context, url);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text(
                            'This file is unavailable. Check your access or try again.')),
                  );
                }
              }
            },
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.adaptiveSurface(brightness),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: AppColors.adaptiveBorder(brightness)),
              ),
              child: Row(
                children: [
                  Icon(
                    _iconFor(attachment),
                    size: 20,
                    color: infoColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          attachment.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.adaptiveTextPrimary(brightness),
                          ),
                        ),
                        if (subtitleParts.isNotEmpty)
                          Text(
                            subtitleParts.join(' · '),
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.adaptiveTextMuted(brightness),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  MediaDownloadButton(
                    url: attachment.url,
                    fileName: attachment.name,
                    mimeType: attachment.mimeType,
                  ),
                  const SizedBox(width: 4),
                  if (trailing != null)
                    trailing!(attachment)
                  else
                    Icon(
                      Icons.open_in_new,
                      size: 16,
                      color: AppColors.adaptiveTextSecondary(brightness),
                    ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Icon-only button for downloading an image, PDF, video, or attachment to the
/// user's device without triggering parent card tap handlers.
class MediaDownloadButton extends StatefulWidget {
  const MediaDownloadButton({
    super.key,
    required this.url,
    this.fileName,
    this.mimeType,
  })  : _overlay = false,
        iconSize = 18,
        overlayPadding = 5,
        borderRadius = 6;

  const MediaDownloadButton.overlay({
    super.key,
    required this.url,
    this.fileName,
    this.mimeType,
    this.iconSize = 16,
    this.overlayPadding = 5,
    this.borderRadius = 6,
  }) : _overlay = true;

  final String url;
  final String? fileName;
  final String? mimeType;
  final bool _overlay;
  final double iconSize;
  final double overlayPadding;
  final double borderRadius;

  @override
  State<MediaDownloadButton> createState() => _MediaDownloadButtonState();
}

class _MediaDownloadButtonState extends State<MediaDownloadButton> {
  bool _downloading = false;

  Future<void> _download() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final savedLocation = await MediaDownloadService.saveFile(
        url: await AttachmentAccess.resolve(widget.url),
        fileName: widget.fileName,
        mimeType: widget.mimeType,
      );
      if (messenger != null && messenger.mounted) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(content: Text('Saved to $savedLocation')),
        );
      }
    } catch (_) {
      if (messenger != null && messenger.mounted) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Could not download file. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _downloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget._overlay) {
      return Semantics(
        button: true,
        label: 'Download',
        child: Tooltip(
          message: 'Download',
          child: Material(
            color: Colors.black54,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _downloading ? null : _download,
              child: Padding(
                padding: EdgeInsets.all(widget.overlayPadding),
                child: _downloading
                    ? SizedBox(
                        width: widget.iconSize,
                        height: widget.iconSize,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : Icon(
                        Icons.download_rounded,
                        size: widget.iconSize,
                        color: AppColors.white,
                      ),
              ),
            ),
          ),
        ),
      );
    }

    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    return IconButton(
      onPressed: _downloading ? null : _download,
      tooltip: 'Download',
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      padding: EdgeInsets.zero,
      icon: _downloading
          ? SizedBox(
              width: widget.iconSize,
              height: widget.iconSize,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: infoColor,
              ),
            )
          : Icon(
              Icons.download_rounded,
              size: widget.iconSize,
              color: infoColor,
            ),
    );
  }
}

/// Renders structured external links attached to a post as clickable cards/pills.
class PostLinksList extends StatelessWidget {
  const PostLinksList({
    super.key,
    required this.links,
    this.trailing,
  });

  final Widget Function(PostLink)? trailing;
  final List<PostLink> links;

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: links.map((link) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: InkWell(
            onTap: () => openExternalUrl(context, link.normalizedUrl),
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: infoColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(
                  color: infoColor.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.link,
                    size: 18,
                    color: infoColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          link.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: infoColor,
                          ),
                        ),
                        Text(
                          link.normalizedUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.adaptiveTextSecondary(brightness),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (trailing != null)
                    trailing!(link)
                  else
                    Icon(
                      Icons.arrow_outward,
                      size: 16,
                      color: infoColor,
                    ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Locally queued image (either newly picked bytes or an existing remote URL).
class PendingImageItem {
  const PendingImageItem({
    this.pickedFile,
    this.existingUrl,
  });

  final PickedBinaryFile? pickedFile;
  final String? existingUrl;

  Uint8List? get bytes => pickedFile?.bytes;
}

/// Locally queued attachment (either newly picked bytes or an existing remote attachment).
class PendingAttachmentItem {
  const PendingAttachmentItem({
    this.pickedFile,
    this.existingAttachment,
  });

  final PickedBinaryFile? pickedFile;
  final PostAttachment? existingAttachment;

  String get displayName =>
      pickedFile?.name ?? existingAttachment?.name ?? 'Attachment';

  int? get sizeBytes => pickedFile?.sizeBytes ?? existingAttachment?.sizeBytes;

  bool get isVideo =>
      pickedFile?.mimeType.startsWith('video/') ??
      existingAttachment?.isVideo ??
      false;
}

/// Shared composer panel used by both Main Page and Community/Class/Club post sheets
/// to attach images, files (PDF/docs/slides), and external links.
class MediaAttachmentEditor extends StatelessWidget {
  const MediaAttachmentEditor({
    super.key,
    required this.images,
    required this.onPickImages,
    required this.onRemoveImage,
    this.attachments = const [],
    this.onPickAttachments,
    this.onRemoveAttachment,
    this.onPickVideo,
    this.links = const [],
    this.onAddLink,
    this.onRemoveLink,
    this.allowMultipleImages = true,
    this.allowAttachments = true,
    this.allowLinks = true,
    this.imageButtonLabel = 'Add Photos',
  });

  final List<PendingImageItem> images;
  final VoidCallback onPickImages;
  final void Function(int index) onRemoveImage;

  final List<PendingAttachmentItem> attachments;
  final VoidCallback? onPickAttachments;
  final void Function(int index)? onRemoveAttachment;
  final VoidCallback? onPickVideo;

  final List<PostLink> links;
  final void Function(PostLink link)? onAddLink;
  final void Function(int index)? onRemoveLink;

  final bool allowMultipleImages;
  final bool allowAttachments;
  final bool allowLinks;
  final String imageButtonLabel;

  Future<void> _showAddLinkDialog(BuildContext context) async {
    final added = await showDialog<PostLink>(
      context: context,
      builder: (_) => const _AddLinkDialog(),
    );

    if (added != null) {
      onAddLink?.call(added);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Action bar
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ActionChipButton(
              icon: Icons.add_photo_alternate_outlined,
              label: imageButtonLabel,
              onTap: onPickImages,
            ),
            if (allowAttachments && onPickAttachments != null)
              _ActionChipButton(
                icon: Icons.attach_file,
                label: 'Attach File',
                onTap: onPickAttachments!,
              ),
            if (onPickVideo != null)
              _ActionChipButton(
                icon: Icons.video_library_outlined,
                label: 'Add Video',
                onTap: onPickVideo!,
              ),
            if (allowLinks && onAddLink != null)
              _ActionChipButton(
                icon: Icons.add_link,
                label: 'Add Link',
                onTap: () => _showAddLinkDialog(context),
              ),
          ],
        ),

        // Image previews
        if (images.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final item = images[index];
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      child: item.bytes != null
                          ? Image.memory(
                              item.bytes!,
                              width: 88,
                              height: 88,
                              fit: BoxFit.cover,
                            )
                          : SmartPostImage(
                              url: item.existingUrl ?? '',
                              width: 88,
                              height: 88,
                              fit: BoxFit.cover,
                            ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: GestureDetector(
                        onTap: () => onRemoveImage(index),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Colors.black87,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 14,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],

        // Attachment chips
        if (attachments.isNotEmpty) ...[
          const SizedBox(height: 10),
          ...List.generate(attachments.length, (i) {
            final item = attachments[i];
            final kb = item.sizeBytes != null
                ? ' (${(item.sizeBytes! / 1024).toStringAsFixed(0)} KB)'
                : '';
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.adaptiveCard(brightness),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: AppColors.adaptiveBorder(brightness)),
              ),
              child: Row(
                children: [
                  Icon(
                      item.isVideo
                          ? Icons.video_file_outlined
                          : Icons.description_outlined,
                      size: 16,
                      color: infoColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${item.displayName}$kb',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.adaptiveTextPrimary(brightness),
                      ),
                    ),
                  ),
                  if (onRemoveAttachment != null)
                    InkWell(
                      onTap: () => onRemoveAttachment!(i),
                      child: Icon(
                        Icons.close,
                        size: 16,
                        color: AppColors.adaptiveTextSecondary(brightness),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],

        // Link chips
        if (links.isNotEmpty) ...[
          const SizedBox(height: 8),
          ...List.generate(links.length, (i) {
            final link = links[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: infoColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(
                  color: infoColor.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.link, size: 16, color: infoColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${link.displayTitle} · ${link.normalizedUrl}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: infoColor,
                      ),
                    ),
                  ),
                  if (onRemoveLink != null)
                    InkWell(
                      onTap: () => onRemoveLink!(i),
                      child: Icon(
                        Icons.close,
                        size: 16,
                        color: AppColors.adaptiveTextSecondary(brightness),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _AddLinkDialog extends StatefulWidget {
  const _AddLinkDialog();

  @override
  State<_AddLinkDialog> createState() => _AddLinkDialogState();
}

class _AddLinkDialogState extends State<_AddLinkDialog> {
  final _formKey = GlobalKey<FormState>();
  final _urlCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();

  @override
  void dispose() {
    _urlCtrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary =
        AppColors.adaptiveTextPrimary(Theme.of(context).brightness);
    return AlertDialog(
      title: Text(
        'Add Link',
        style: TextStyle(color: textPrimary, fontSize: 16),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _urlCtrl,
              style: TextStyle(color: textPrimary),
              decoration: const InputDecoration(
                labelText: 'URL *',
                hintText: 'https://forms.gle/...',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Enter a URL';
                }
                final candidate = v.trim().startsWith('http')
                    ? v.trim()
                    : 'https://${v.trim()}';
                final uri = Uri.tryParse(candidate);
                if (uri == null || !uri.host.contains('.')) {
                  return 'Enter a valid web address';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _labelCtrl,
              style: TextStyle(color: textPrimary),
              decoration: const InputDecoration(
                labelText: 'Title / Label (optional)',
                hintText: 'e.g. Registration Form, Notes Drive',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(
              PostLink(
                url: _urlCtrl.text.trim(),
                label: _labelCtrl.text.trim().isEmpty
                    ? null
                    : _labelCtrl.text.trim(),
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.adaptiveTextPrimary(brightness),
        side: BorderSide(color: AppColors.adaptiveBorder(brightness)),
        backgroundColor: AppColors.adaptiveSurfaceVariant(brightness),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }
}
