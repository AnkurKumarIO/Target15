import 'package:material_ui/material_ui.dart';
import '../constants/design_tokens.dart';

/// Search input shared by feeds and directories. Callers own query timing.
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
    this.onSubmitted,
    this.onClose,
    this.autofocus = false,
    this.action,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClose;
  final bool autofocus;
  final Widget? action;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  TextEditingController? _local;

  @override
  void dispose() {
    _local?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller =
        widget.controller ?? (_local ??= TextEditingController());
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        autofocus: widget.autofocus,
        textInputAction: TextInputAction.search,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: AppTextStyles.labelMedium
              .copyWith(color: Theme.of(context).hintColor),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg)),
          prefixIcon: widget.onClose == null
              ? const Icon(Icons.search, size: 20)
              : IconButton(
                  tooltip: 'Close search',
                  icon: const Icon(Icons.arrow_back, size: 20),
                  onPressed: widget.onClose),
          suffixIcon: value.text.isEmpty && widget.action == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (value.text.isNotEmpty)
                      IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () {
                            controller.clear();
                            widget.onChanged('');
                          }),
                    if (widget.action != null) widget.action!,
                  ],
                ),
        ),
      ),
    );
  }
}
