import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import '../data/app_update_service.dart';
import '../domain/app_release_model.dart';

/// Shows a bottom-sheet style dialog informing the user of a new version.
///
/// If [release.isMandatory] is true the dialog is not dismissible and the
/// entire app is blocked until the update is installed.
class UpdateDialog extends ConsumerStatefulWidget {
  const UpdateDialog({super.key, required this.release});

  final AppReleaseModel release;

  @override
  ConsumerState<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<UpdateDialog> {
  bool _downloading = false;
  String? _error;

  Future<void> _startDownload() async {
    setState(() {
      _downloading = true;
      _error = null;
    });

    try {
      await ref.read(appUpdateServiceProvider).downloadAndInstall(
        widget.release,
        onProgress: (p) {
          ref.read(downloadProgressProvider.notifier).state = p;
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _error = e.toString();
        });
        ref.read(downloadProgressProvider.notifier).state = null;
      }
    }
    // Don't reset _downloading on success — the installer UI takes over.
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(downloadProgressProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final isMandatory = widget.release.isMandatory;

    return PopScope(
      // Prevent back-button dismiss if mandatory
      canPop: !isMandatory && !_downloading,
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.adaptiveBorder(brightness),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Icon + headline
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.system_update_outlined,
                    color: colorScheme.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMandatory
                            ? 'Required Update'
                            : 'Update Available',
                        style: AppTextStyles.titleMedium
                            .copyWith(color: textPrimary),
                      ),
                      Text(
                        'Version ${widget.release.versionName}',
                        style: TextStyle(fontSize: 13, color: textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Mandatory warning
            if (isMandatory) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: AppColors.warning, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This update is required to continue using the app.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Release notes
            if (widget.release.releaseNotes.isNotEmpty) ...[
              Text(
                "What's new",
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.release.releaseNotes,
                style: TextStyle(fontSize: 13, color: textSecondary, height: 1.5),
              ),
              const SizedBox(height: 20),
            ],

            // Progress bar
            if (_downloading) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor:
                      colorScheme.primary.withValues(alpha: 0.15),
                  valueColor:
                      AlwaysStoppedAnimation<Color>(colorScheme.primary),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  progress != null
                      ? 'Downloading… ${(progress * 100).toStringAsFixed(0)}%'
                      : 'Starting download…',
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Error
            if (_error != null) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Download failed. Tap "Update Now" to retry.\n$_error',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.danger),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Action buttons
            Row(
              children: [
                // Skip (only shown for optional updates, not while downloading)
                if (!isMandatory && !_downloading) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding:
                            const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(
                            color: AppColors.adaptiveBorder(brightness)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Later',
                        style: TextStyle(color: textSecondary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],

                // Update / downloading
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _downloading ? null : _startDownload,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      disabledBackgroundColor:
                          colorScheme.primary.withValues(alpha: 0.6),
                    ),
                    child: _downloading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Update Now',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
