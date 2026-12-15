import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';

class PermissionPrompt {
  PermissionPrompt._();

  static const _notifications = _PermEntry(
    icon: Icons.notifications_outlined,
    title: 'Phone notifications',
    subtitle:
        'Show inbox messages on this phone after sign-in, including on the lock screen if allowed.',
    permission: Permission.notification,
  );
  static const _updates = _PermEntry(
    icon: Icons.system_update_outlined,
    title: 'Install app updates',
    subtitle:
        'For APK updates, turn on “Allow from this source” for College Buddy in Android settings.',
    permission: Permission.requestInstallPackages,
  );

  static Future<void> checkAndPrompt(
    BuildContext context, {
    required int sdk,
    required VoidCallback onNotificationsAllowed,
  }) async {
    final status = await Permission.notification.status;
    final missing = [
      if (!status.isGranted) _notifications,
      if (sdk >= 26 && !await Permission.requestInstallPackages.isGranted)
        _updates,
    ];
    if (!context.mounted || missing.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PermissionSheet(
        entries: missing,
        notificationSettings: sdk < 33 || status.isPermanentlyDenied,
        onNotificationsAllowed: onNotificationsAllowed,
      ),
    );
  }
}

class _PermissionSheet extends StatefulWidget {
  const _PermissionSheet(
      {required this.entries,
      required this.notificationSettings,
      required this.onNotificationsAllowed});
  final List<_PermEntry> entries;
  final bool notificationSettings;
  final VoidCallback onNotificationsAllowed;

  @override
  State<_PermissionSheet> createState() => _PermissionSheetState();
}

class _PermissionSheetState extends State<_PermissionSheet> {
  late final _pending = List.of(widget.entries);
  late bool _settings = widget.notificationSettings;
  late final AppLifecycleListener _listener;
  _PermEntry? _busy;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted || _closing) return;
    try {
      for (final entry in List.of(_pending)) {
        final status = await entry.permission.status;
        if (!mounted || _closing) return;
        if (status.isGranted &&
            _pending.remove(entry) &&
            entry.permission == Permission.notification) {
          widget.onNotificationsAllowed();
        }
        if (entry.permission == Permission.notification &&
            status.isPermanentlyDenied) {
          _settings = true;
        }
      }
      if (!mounted || _closing) return;
      setState(() {});
      if (_pending.isEmpty && ModalRoute.of(context)?.isCurrent == true) {
        _closing = true;
        Navigator.pop(context);
      }
    } on PlatformException {
      debugPrint('Unable to refresh Android permissions.');
    }
  }

  Future<void> _grant(_PermEntry entry) async {
    setState(() => _busy = entry);
    try {
      if (entry.permission == Permission.notification && _settings) {
        await openAppSettings();
      } else {
        // requestInstallPackages opens the per-app Android installer settings.
        await entry.permission.request();
      }
      await _refresh();
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Please check permissions in Android settings.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final brightness = theme.brightness;
    final border = AppColors.adaptiveBorder(brightness);
    final muted = AppColors.adaptiveTextSecondary(brightness);

    return SafeArea(
        child: SingleChildScrollView(
            child: Container(
      padding: EdgeInsets.fromLTRB(
          24, 20, 24, MediaQuery.of(context).viewInsets.bottom + 32),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Quick Setup',
              style: AppTextStyles.titleMedium
                  .copyWith(color: cs.onSurface, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            'Choose what to allow. We’ll ask about missing permissions when you reopen the app.',
            style: TextStyle(fontSize: 13, color: muted),
          ),
          const SizedBox(height: 20),

          // Permission cards
          ..._pending.map((entry) => _PermCard(
                entry: entry,
                loading: _busy != null,
                active: _busy == entry,
                settings:
                    entry.permission == Permission.notification && _settings,
                onGrant: () => _grant(entry),
              )),

          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _busy != null ? null : () => Navigator.pop(context),
                child: Text('Skip for now',
                    style: TextStyle(fontSize: 13, color: muted)),
              ),
            ],
          ),
        ],
      ),
    )));
  }
}

class _PermCard extends StatelessWidget {
  const _PermCard({
    required this.entry,
    required this.loading,
    required this.active,
    required this.settings,
    required this.onGrant,
  });
  final _PermEntry entry;
  final bool loading;
  final bool active;
  final bool settings;
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final border = AppColors.adaptiveBorder(brightness);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(entry.icon, size: 20, color: cs.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.title,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: cs.onSurface)),
                const SizedBox(height: 2),
                Text(entry.subtitle,
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.adaptiveTextSecondary(brightness),
                        height: 1.4)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 34,
            child: ElevatedButton(
              onPressed: loading ? null : onGrant,
              style: ElevatedButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                textStyle:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              child: active
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: cs.onPrimary),
                    )
                  : Text(settings ? 'Settings' : 'Allow'),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Data ──────────────────────────────────────────────────────────────────────

class _PermEntry {
  const _PermEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.permission,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Permission permission;
}
