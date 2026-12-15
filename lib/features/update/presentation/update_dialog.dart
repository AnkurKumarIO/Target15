import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/widgets/app_logo.dart';
import '../data/app_update_service.dart';
import '../domain/app_release_model.dart';

class UpdateDialog extends ConsumerStatefulWidget {
  const UpdateDialog({super.key, required this.release});
  final AppReleaseModel release;

  @override
  ConsumerState<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends ConsumerState<UpdateDialog> {
  bool _downloading = false;
  int _received = 0;
  int _total = 0;
  String? _error;

  Future<void> _startDownload() async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _received = 0;
      _total = widget.release.sizeBytes ?? 0;
      _error = null;
    });

    try {
      await ref.read(appUpdateServiceProvider).downloadAndInstall(
        widget.release,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
          });
        },
      );
    } on PlatformException catch (e) {
      _error = e.code == 'PERMISSION_DENIED'
          ? 'Allow College Buddy to install updates in Android settings, then try again.'
          : 'The installer could not open. Please try again.';
    } catch (_) {
      _error = 'The download failed. Check your connection and try again.';
    } finally {
      // Android may return to this sheet if installation is cancelled.
      if (mounted) setState(() => _downloading = false);
    }
  }

  String _mb(int bytes) => '${(bytes / 1000000).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final release = widget.release;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final gold = logoGold(theme.brightness == Brightness.dark);
    final date = release.publishedAt;
    final current = release.installedVersion;
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
    final details = [
      if (date != null) MaterialLocalizations.of(context).formatShortDate(date),
      if ((release.sizeBytes ?? 0) > 0) _mb(release.sizeBytes!),
    ];
    final secondary =
        theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant);
    return PopScope(
      canPop: !release.isMandatory && !_downloading,
      child: Material(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                    child: SizedBox.square(
                  dimension: 108,
                  child: Stack(alignment: Alignment.center, children: [
                    const AppLogo(width: 86),
                    if (_downloading)
                      Positioned.fill(
                          child: CircularProgressIndicator(
                        value: progress,
                        color: gold,
                        strokeWidth: 3,
                        strokeCap: StrokeCap.round,
                        backgroundColor: gold.withValues(alpha: .16),
                      )),
                  ]),
                )),
                Text(
                  _downloading
                      ? 'Downloading update'
                      : release.isMandatory
                          ? 'Update required'
                          : 'Update available',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text('College Buddy  ·  Version ${release.versionName}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                if (details.isNotEmpty)
                  Text(details.join('  ·  '),
                      style: secondary, textAlign: TextAlign.center),
                if (current != null && current != release.versionName)
                  Text('Installed version $current',
                      style: secondary, textAlign: TextAlign.center),
                if (release.isMandatory) ...[
                  const SizedBox(height: 16),
                  const Text('Update College Buddy to continue using the app.',
                      textAlign: TextAlign.center),
                ],
                if (_downloading) ...[
                  const SizedBox(height: 24),
                  Text(
                      progress == null
                          ? '${_mb(_received)} downloaded'
                          : '${(progress * 100).floor()}%  ·  ${_mb(_received)} of ${_mb(_total)}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                      'Android will prompt you to install the update when the download is complete.',
                      style: secondary,
                      textAlign: TextAlign.center),
                ] else ...[
                  if (release.releaseNotes.isNotEmpty) ...[
                    const Divider(height: 36),
                    Text('Release highlights',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    for (final note in release.releaseNotes.split('\n'))
                      Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                    padding: const EdgeInsets.only(
                                        top: 7, right: 12),
                                    child: DecoratedBox(
                                        decoration: BoxDecoration(
                                            color: gold,
                                            shape: BoxShape.circle),
                                        child: const SizedBox.square(
                                            dimension: 5))),
                                Expanded(
                                    child: Text(note,
                                        style: theme.textTheme.bodyMedium)),
                              ])),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                        liveRegion: true,
                        child: Text(_error!,
                            style: TextStyle(color: colors.error))),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _startDownload,
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12))),
                    child: Text(_error == null ? 'Update now' : 'Try again'),
                  ),
                  if (!release.isMandatory)
                    TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Later')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
