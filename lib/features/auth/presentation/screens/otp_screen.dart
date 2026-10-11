import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import '../auth_controller.dart';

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
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    if (!_formKey.currentState!.validate()) return;

    final token = _otpController.text.trim();
    final success = await ref
        .read(authControllerProvider.notifier)
        .verifyOtp(widget.email, token);

    if (mounted && !success) {
      final errorState = ref.read(authControllerProvider);
      final msg = errorState.hasError
          ? errorState.error.toString().replaceAll('Exception: ', '')
          : 'Invalid or expired code. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _handleResend() async {
    final success = await ref
        .read(authControllerProvider.notifier)
        .sendOtp(widget.email);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? 'New verification code sent to ${widget.email}'
              : 'Failed to resend code. Please try again later.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify Email'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.mark_email_unread_outlined,
                      size: 32,
                      color: AppColors.primary,
                    ),
                  ),
                  AppSpacing.gapH20,

                  const Text(
                    'Check Your Email',
                    style: AppTextStyles.displayMedium,
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH8,
                  Text(
                    'We sent a 6-digit one-time passcode to:',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH4,
                  Text(
                    widget.email,
                    style: AppTextStyles.titleSmall.copyWith(color: AppColors.primary),
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH24,

                  // OTP Input
                  AppTextField(
                    controller: _otpController,
                    label: '6-Digit Passcode',
                    hint: '123456',
                    prefixIcon: const Icon(Icons.password_outlined),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    validator: Validators.validateOtp,
                    autofocus: true,
                    onFieldSubmitted: (_) => _handleVerify(),
                  ),
                  AppSpacing.gapH20,

                  // Verify Button
                  AppButton(
                    label: 'Verify & Sign In',
                    isLoading: isLoading,
                    icon: const Icon(Icons.check_circle_outline),
                    onPressed: _handleVerify,
                  ),
                  AppSpacing.gapH16,

                  // Resend and Back actions
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Didn\'t receive the code? ',
                        style: AppTextStyles.bodySmall,
                      ),
                      GestureDetector(
                        onTap: isLoading ? null : _handleResend,
                        child: Text(
                          'Resend Code',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.gapH12,

                  TextButton(
                    onPressed: () => context.pop(),
                    child: const Text('Use a different email address'),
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
