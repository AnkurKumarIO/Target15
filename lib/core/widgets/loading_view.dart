import 'package:material_ui/material_ui.dart';
import '../constants/design_tokens.dart';
import 'app_logo.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({
    super.key,
    this.message,
    this.size = 80,
  });

  final String? message;
  final double size;

  @override
  Widget build(BuildContext context) {
    final gold = logoGold(Theme.of(context).brightness == Brightness.dark);
    return Center(
      child: Semantics(
          liveRegion: true,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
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
                                semanticsLabel:
                                    message == null ? 'Loading' : null,
                                strokeWidth: 3,
                                strokeCap: StrokeCap.round,
                                color: gold,
                                backgroundColor: gold.withValues(alpha: 0.16),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (message != null) ...[
                    Flexible(
                        flex: 2,
                        child: SingleChildScrollView(
                            primary: false,
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: Text(
                              message!,
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.7),
                              ),
                              textAlign: TextAlign.center,
                            ))),
                  ],
                ],
              ))),
    );
  }
}
