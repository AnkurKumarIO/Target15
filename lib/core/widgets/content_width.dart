import 'package:material_ui/material_ui.dart';

/// Leaves narrow layouts at their natural width. Keep the surrounding
/// scaffold full screen so navigation, drawers and overlays retain their bounds.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 760});
  const ContentWidth.dashboard({super.key, required this.child})
      : maxWidth = 920;
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}
