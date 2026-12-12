import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';

/// Checks notification + install-unknown-apps permissions once per session
/// and shows a bottom sheet if any are missing.
///
/// Call [PermissionPrompt.checkAndPrompt] from a [PostFrameCallback] after
/// the shell is rendered.
class PermissionPrompt {
  PermissionPrompt._();

  static bool _shown = false;

  static Future<void> checkAndPrompt(BuildContext context) async {
    if (_shown || !Platform.isAndroid) return;
    _shown = true;

    final missing = <_PermEntry>[];

    // ── Notification permission (Android 13+) ─────────────────────────────
    final notifStatus = await Permission.notification.status;
    if (!notifStatus.isGranted) {
      missing.add(const _PermEntry(
        icon: Icons.notifications_outlined,
        title: 'Allow Notifications',
        subtitle:
            'Get instant alerts for campus announcements, events and updates.',
        permission: Permission.notification,
        isInstall: false,
      ));
    }

    // ── Install unknown apps (Android 8+) ─────────────────────────────────
    final installStatus = await Permission.requestInstallPackages.status;
    if (!installStatus.isGranted) {
      missing.add(const _PermEntry(
        icon: Icons.system_update_outlined,
        title: 'Allow App Updates',
        subtitle:
            'Let College Buddy install its own updates directly — no manual APK needed.',
        permission: Permission.requestInstallPackages,
        isInstall: true,
      ));
    }

    if (missing.isEmpty) return;
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PermissionSheet(entries: missing),
    );
  }
}

// ── Bottom sheet ──────────────────────────────────────────────────────────────

class _PermissionSheet extends StatefulWidget {
  const _PermissionSheet({required this.entries});
  final List<_PermEntry> entries;

  @override
  State<_PermissionSheet> createState() => _PermissionSheetState();
}

class _PermissionSheetState extends State<_PermissionSheet> {
  late final List<_PermEntry> _pending;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _pending = List.of(widget.entries);
  }

  Future<void> _grant(_PermEntry entry) async {
    setState(() => _loading = true);

    if (entry.isInstall) {
      // Opens Settings → Install unknown apps for this app
      await openAppSettings();
    } else {
      await entry.permission.request();
    }

    // Re-check after returning from Settings / dialog
    final status = await entry.permission.status;
    setState(() {
      _loading = false;
      if (status.isGranted) _pending.remove(entry);
    });

    if (_pending.isEmpty && mounted) Navigator.of(context).pop();
  }

  void _skipAll() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final brightness = theme.brightness;
    final border = AppColors.adaptiveBorder(brightness);
    final muted = AppColors.adaptiveTextSecondary(brightness);

    return Container(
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
            'Allow these permissions so College Buddy works fully.',
            style: TextStyle(fontSize: 13, color: muted),
          ),
          const SizedBox(height: 20),

          // Permission cards
          ..._pending.map((entry) => _PermCard(
                entry: entry,
                loading: _loading,
                onGrant: () => _grant(entry),
              )),

          const SizedBox(height: 16),

          // "Skip for now" only after all granted or user wants to dismiss
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _loading ? null : _skipAll,
                child: Text('Skip for now',
                    style: TextStyle(fontSize: 13, color: muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PermCard extends StatelessWidget {
  const _PermCard({
    required this.entry,
    required this.loading,
    required this.onGrant,
  });
  final _PermEntry entry;
  final bool loading;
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                textStyle: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.bold),
              ),
              child: loading
                  ? SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: cs.onPrimary),
                    )
                  : const Text('Allow'),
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
    required this.isInstall,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Permission permission;
  final bool isInstall; // install perm needs openAppSettings() not .request()
}
