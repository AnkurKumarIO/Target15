import 'package:college_buddy/core/widgets/app_search_field.dart';
import 'dart:async';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';

/// Compact until opened. An empty query restores the original feed immediately.
class FeedSearch extends StatefulWidget {
  const FeedSearch(
      {super.key,
      required this.hint,
      required this.onChanged,
      this.title,
      this.initialQuery = '',
      this.alwaysVisible = false})
      : assert(alwaysVisible || title != null);
  final String hint;
  final String initialQuery;
  final ValueChanged<String> onChanged;
  final String? title;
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
      return Row(children: [
        Expanded(
            child: Semantics(header: true, child: SectionTitle(widget.title!))),
        IconButton(
            tooltip: widget.hint,
            icon: const Icon(Icons.search, size: 20),
            onPressed: expand),
      ]);
    }
    return AppSearchField(
        controller: controller,
        hint: widget.hint,
        autofocus: !widget.alwaysVisible,
        onChanged: _change,
        onSubmitted: _submit,
        onClose: widget.alwaysVisible
            ? null
            : () {
                controller.clear();
                _submit('');
                setState(() => open = false);
              });
  }
}

/// Keeps the controls accessible once the feed introduction scrolls away.
class PinnedFeedSearch extends StatelessWidget {
  const PinnedFeedSearch({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => PinnedHeaderSliver(
        child: Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: child,
          ),
        ),
      );
}
