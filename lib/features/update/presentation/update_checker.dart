import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shell/presentation/widgets/permission_prompt.dart';
import '../data/app_update_service.dart';
import 'update_dialog.dart';

/// Wraps the app shell. On first frame after login it:
///   1. Prompts for notification + install-unknown-apps permissions (once).
///   2. Checks GitHub for a newer release and shows the update dialog.
class UpdateChecker extends ConsumerStatefulWidget {
  const UpdateChecker({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<UpdateChecker> createState() => _UpdateCheckerState();
}

class _UpdateCheckerState extends ConsumerState<UpdateChecker> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    if (_checked || !mounted) return;
    _checked = true;

    // 1. Permission prompts first — user grants install permission here,
    //    so the update download that follows will work immediately.
    await PermissionPrompt.checkAndPrompt(context);
    if (!mounted) return;

    // 2. Update check
    final update = await ref.read(pendingUpdateProvider.future);
    if (update == null || !mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isDismissible: !update.isMandatory,
      enableDrag: !update.isMandatory,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => UpdateDialog(release: update),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
