import 'package:material_ui/material_ui.dart';
import 'empty_view.dart';

class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.message,
    this.title = 'Unable to load',
    this.onRetry,
    this.retryLabel = 'Try Again',
  });

  final String message;
  final String title;
  final String retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyView(
        title: title,
        subtitle: message,
        icon: Icons.info_outline_rounded,
        accent: Theme.of(context).colorScheme.error,
        actionLabel: retryLabel,
        actionIcon: Icons.refresh_rounded,
        onAction: onRetry);
  }
}

/// Compact recovery for part of a screen, such as a form's class selector.
class InlineFailure extends StatelessWidget {
  const InlineFailure(
      {super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
        liveRegion: true,
        child: Row(children: [
          Icon(Icons.info_outline, color: colors.error, size: 18),
          const SizedBox(width: 8),
          Expanded(
              child:
                  Text(message, style: Theme.of(context).textTheme.bodyMedium)),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ]));
  }
}
