import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the action accessible when the heading wraps on smaller screens.
class ManagementHeading extends StatelessWidget {
  const ManagementHeading(this.title, {super.key, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Semantics(header: true, child: SectionTitle(title)),
          if (action != null) action!,
        ],
      );
}
