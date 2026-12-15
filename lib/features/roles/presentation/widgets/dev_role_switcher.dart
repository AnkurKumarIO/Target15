import 'package:material_ui/material_ui.dart';

/// Dev role switcher has been removed for production.
/// This widget is now a transparent passthrough.
class DevRoleSwitcher extends StatelessWidget {
  const DevRoleSwitcher({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
