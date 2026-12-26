import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'saved_items.dart';

class SaveButton extends ConsumerStatefulWidget {
  const SaveButton(this.post,
      {super.key, this.kind = SavedKind.post, this.url = '', this.savedItem});
  final Object post;
  final SavedKind kind;
  final String url;
  final SavedItem? savedItem;
  @override
  ConsumerState<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends ConsumerState<SaveButton> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final item = widget.savedItem ??
        SavedItem.forPost(widget.post, kind: widget.kind, url: widget.url);
    final keys = ref.watch(savedKeysProvider);
    final saved = widget.savedItem != null ||
        (keys.valueOrNull?.containsKey(item.key) ?? false);
    return IconButton(
      tooltip: saved ? 'Remove from Saved Items' : 'Save ${item.key.kind.name}',
      iconSize: 21,
      visualDensity: VisualDensity.compact,
      icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
      onPressed: busy || (keys.isLoading && widget.savedItem == null)
          ? null
          : () async {
              setState(() => busy = true);
              try {
                final scope = ProviderScope.containerOf(context, listen: false);
                await changeSaved(scope, item, !saved);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                      duration: const Duration(seconds: 2),
                      content: Text(saved
                          ? 'Removed from Saved Items'
                          : 'Added to Saved Items')));
              } catch (_) {
                if (context.mounted) {
                  ref.invalidate(savedKeysProvider);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text(
                          'Couldn’t update Saved Items. Check your connection and try again.')));
                }
              } finally {
                if (mounted) setState(() => busy = false);
              }
            },
    );
  }
}
