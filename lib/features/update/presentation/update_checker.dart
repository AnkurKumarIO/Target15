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
    this.disconnected,
  });

  final Widget child;
  final ValueListenable<bool>? disconnected;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  ConsumerState<UpdateChecker> createState() => _UpdateCheckerState();
}

class _UpdateCheckerState extends ConsumerState<UpdateChecker> {
  bool _checking = false;
  bool _ready = false;
  bool _prompted = false;

  void _connectionChanged() {
    if (_ready && widget.disconnected?.value == false) _run();
  }

  @override
  void didUpdateWidget(UpdateChecker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.disconnected != widget.disconnected) {
      oldWidget.disconnected?.removeListener(_connectionChanged);
      widget.disconnected?.addListener(_connectionChanged);
    }
  }

  @override
  void dispose() {
    widget.disconnected?.removeListener(_connectionChanged);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    widget.disconnected?.addListener(_connectionChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Supabase may restore a session and GoRouter may redirect through the
      // auth/onboarding screens during the first frame. Wait for that initial
      // navigation to settle before presenting a modal update prompt.
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      _ready = true;
      if (mounted) _run();
    });
  }

  Future<void> _run() async {
    if (_checking ||
        _prompted ||
        !mounted ||
        widget.disconnected?.value == true) {
      return;
    }

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    _checking = true;
    final update = await ref
        .refresh(pendingUpdateProvider.future)
        .whenComplete(() => _checking = false);
    if (update == null || !mounted) return;

    final sheetContext = widget.navigatorKey?.currentContext ?? context;
    if (!sheetContext.mounted || Navigator.maybeOf(sheetContext) == null) {
      return;
    }

    _prompted = true;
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
