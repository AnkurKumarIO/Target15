import 'package:material_ui/material_ui.dart';

/// Small circular unread indicator dot used on tab labels and community cards.
class UnreadRedDot extends StatelessWidget {
  const UnreadRedDot({super.key, this.size = 8});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.error,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Tab label paired with an optional [UnreadRedDot] next to the text.
class TabLabelWithDot extends StatelessWidget {
  const TabLabelWithDot({
    super.key,
    required this.label,
    required this.showDot,
  });

  final String label;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    if (!showDot) return Text(label);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label),
        const SizedBox(width: 6),
        const UnreadRedDot(),
      ],
    );
  }
}
