import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';

class PostImageCarousel extends StatefulWidget {
  const PostImageCarousel({super.key, required this.imageUrls});

  final List<String> imageUrls;

  @override
  State<PostImageCarousel> createState() => _PostImageCarouselState();
}

class _PostImageCarouselState extends State<PostImageCarousel> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrls.isEmpty) return const SizedBox.shrink();
    return AspectRatio(
      aspectRatio: 1.45,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.imageUrls.length,
            onPageChanged: (index) => setState(() => _index = index),
            itemBuilder: (context, index) => GestureDetector(
              onTap: () => showDialog<void>(
                context: context,
                builder: (context) => Dialog.fullscreen(
                  backgroundColor: Colors.black,
                  child: Stack(
                    children: [
                      Center(
                        child: InteractiveViewer(
                          child: Image(
                            image: _imageProvider(widget.imageUrls[index]),
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white,
                              size: 48,
                            ),
                          ),
                        ),
                      ),
                      SafeArea(
                        child: Align(
                          alignment: Alignment.topRight,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 12, right: 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MediaDownloadButton.overlay(
                                  url: widget.imageUrls[index],
                                  iconSize: 20,
                                  overlayPadding: 8,
                                  borderRadius: 20,
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  tooltip: 'Close image',
                                  onPressed: () => Navigator.pop(context),
                                  icon: const Icon(
                                    Icons.close,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              child: Image(
                image: _imageProvider(widget.imageUrls[index]),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Center(child: Icon(Icons.broken_image_outlined)),
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 12,
            child: MediaDownloadButton.overlay(
              url: widget.imageUrls[_index],
            ),
          ),
          if (widget.imageUrls.length > 1)
            Positioned(
              right: 12,
              bottom: 12,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: Text(
                    '${_index + 1}/${widget.imageUrls.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  ImageProvider _imageProvider(String source) {
    if (source.startsWith('data:image/')) {
      return MemoryImage(
        base64Decode(source.substring(source.indexOf(',') + 1)),
      );
    }
    return NetworkImage(source);
  }
}
