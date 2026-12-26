import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Compact until opened. An empty query restores the original feed immediately.
class FeedSearch extends StatefulWidget {
  const FeedSearch(
      {super.key,
      required this.hint,
      required this.onChanged,
      this.title,
      this.initialQuery = '',
      this.alwaysVisible = false});
  final String hint;
  final String initialQuery;
  final ValueChanged<String> onChanged;
  final Widget? title;
  final bool alwaysVisible;
  @override
  State<FeedSearch> createState() => _FeedSearchState();
}

class _FeedSearchState extends State<FeedSearch> {
  late final controller = TextEditingController(text: widget.initialQuery);
  late bool open = widget.alwaysVisible || widget.initialQuery.isNotEmpty;
  Timer? pending;
  @override
  void dispose() {
    pending?.cancel();
    controller.dispose();
    super.dispose();
  }

  void _submit(String text) {
    pending?.cancel();
    widget.onChanged(text.trim());
  }

  void _change(String text) {
    pending?.cancel();
    if (text.trim().isEmpty || widget.alwaysVisible) {
      _submit(text);
    } else {
      pending = Timer(const Duration(milliseconds: 300), () => _submit(text));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!open) {
      void expand() => setState(() => open = true);
      if (widget.title != null) {
        return Row(children: [
          Expanded(child: widget.title!),
          IconButton(
              tooltip: widget.hint,
              icon: const Icon(Icons.search),
              onPressed: expand),
        ]);
      }
      return Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: expand,
              icon: const Icon(Icons.search, size: 20),
              label: Text(widget.hint)));
    }
    return TextField(
      controller: controller,
      autofocus: !widget.alwaysVisible,
      textInputAction: TextInputAction.search,
      onChanged: _change,
      onSubmitted: _submit,
      decoration: InputDecoration(
        hintText: widget.hint,
        isDense: true,
        border: const OutlineInputBorder(),
        prefixIcon: widget.alwaysVisible
            ? const Icon(Icons.search)
            : IconButton(
                tooltip: 'Close search',
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  controller.clear();
                  _submit('');
                  setState(() => open = false);
                }),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, value, __) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    controller.clear();
                    _submit('');
                  }),
        ),
      ),
    );
  }
}
