import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import '../auth_controller.dart';

/// Shown after a magic link is sent.
/// The user just needs to open their email and tap the link — no code entry.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({
    super.key,
    required this.email,
  });

  final String email;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  bool _resent = false;

  Future<void> _handleResend() async {
    final success = await ref
        .read(authControllerProvider.notifier)
        .sendMagicLink(widget.email);

    if (mounted) {
      if (success) {
        setState(() => _resent = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('New link sent to ${widget.email}'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to resend. Please try again.'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Check Your Email'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.mark_email_unread_outlined,
                      size: 36,
                      color: colorScheme.primary,
                    ),
                  ),
                  AppSpacing.gapH20,

                  const Text(
                    'Magic link sent!',
                    style: AppTextStyles.displayMedium,
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH12,
                  Text(
                    'We sent a sign-in link to:',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH8,
                  Text(
                    widget.email,
                    style: AppTextStyles.titleSmall.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH24,

                  Container(
                    padding: AppSpacing.paddingMd,
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: Column(
                      children: [
                        _Step(
                          number: '1',
                          text: 'Open the newest College Buddy email on this device',
                          color: colorScheme.primary,
                        ),
                        AppSpacing.gapH8,
                        _Step(
                          number: '2',
                          text: 'Tap the "Sign in" button in the email',
                          color: colorScheme.primary,
                        ),
                        AppSpacing.gapH8,
                        _Step(
                          number: '3',
                          text: 'You\'ll be signed in automatically',
                          color: colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapH24,

                  if (_resent)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle,
                              size: 16, color: AppColors.success),
                          AppSpacing.gapW8,
                          Text(
                            'Link resent successfully',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),

                  AppButton(
                    label: 'Resend Link',
                    isLoading: isLoading,
                    icon: const Icon(Icons.refresh),
                    onPressed: _handleResend,
                  ),
                  AppSpacing.gapH16,

                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Use a different email address'),
                  ),

                  AppSpacing.gapH20,
                  Text(
                    'The link expires in 1 hour. Check your spam folder if you don\'t see the email.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: colorScheme.onSurface.withValues(alpha: 0.45),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.text,
    required this.color,
  });

  final String number;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
        AppSpacing.gapW12,
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
