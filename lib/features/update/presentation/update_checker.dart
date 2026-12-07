import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/app_update_service.dart';
import 'update_dialog.dart';

/// Wraps a child widget and shows an update dialog after the first frame
/// if a newer version is available in app_releases.
///
/// Place this around any screen that is reached after authentication —
/// currently wraps [AppShell] so the check fires once per session.
class UpdateChecker extends ConsumerStatefulWidget {
  const UpdateChecker({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpdateChecker> createState() => _UpdateCheckerState();
}

class _UpdateCheckerState extends ConsumerState<UpdateChecker> {
  bool _dialogShown = false;

  @override
  void initState() {
    super.initState();
    // Check after the first frame so the UI is fully rendered first
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowDialog());
  }

  Future<void> _maybeShowDialog() async {
    if (_dialogShown) return;

    final update = await ref.read(pendingUpdateProvider.future);
    if (update == null) return;
    if (!mounted) return;

    _dialogShown = true;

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
