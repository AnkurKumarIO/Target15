import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import '../data/app_update_service.dart';
import 'update_dialog.dart';

/// Checks for APK updates on Android only.
class UpdateChecker extends ConsumerStatefulWidget {
  const UpdateChecker({
    super.key,
    required this.child,
    this.navigatorKey,
  });

  final Widget child;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  ConsumerState<UpdateChecker> createState() => _UpdateCheckerState();
}

class _UpdateCheckerState extends ConsumerState<UpdateChecker> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Supabase may restore a session and GoRouter may redirect through the
      // auth/onboarding screens during the first frame. Wait for that initial
      // navigation to settle before presenting a modal update prompt.
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (mounted) _run();
    });
  }

  Future<void> _run() async {
    if (_checked || !mounted) return;
    _checked = true;

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    final update = await ref.read(pendingUpdateProvider.future);
    if (update == null || !mounted) return;

    final sheetContext = widget.navigatorKey?.currentContext ?? context;
    if (!sheetContext.mounted || Navigator.maybeOf(sheetContext) == null) {
      return;
    }

    await showModalBottomSheet<void>(
      context: sheetContext,
      useRootNavigator: true,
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
