import 'package:flutter/material.dart';
import '../constants/design_tokens.dart';
import 'app_logo.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({
    super.key,
    this.message,
    this.size = 128,
  });

  final String? message;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox.square(
                dimension: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AppLogo(width: size * 0.76),
                    Positioned.fill(
                      child: CircularProgressIndicator(
                        semanticsLabel: message == null ? 'Loading' : null,
                        strokeWidth: 3,
                        strokeCap: StrokeCap.round,
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (message != null) ...[
            AppSpacing.gapH16,
            Text(
              message!,
              style: AppTextStyles.bodyMedium.copyWith(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
