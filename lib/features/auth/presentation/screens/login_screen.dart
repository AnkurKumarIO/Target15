import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/env/app_env.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import '../auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleSendOtp() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim().toLowerCase();
    final success = await ref.read(authControllerProvider.notifier).sendOtp(email);

    if (mounted) {
      if (success) {
        context.push('/otp?email=${Uri.encodeComponent(email)}');
      } else {
        final errorState = ref.read(authControllerProvider);
        final errorMessage = errorState.hasError
            ? errorState.error.toString().replaceAll('Exception: ', '')
            : 'Failed to send OTP code. Please check your email.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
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
                  // App Emblem / Badge
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.school_rounded,
                      size: 44,
                      color: Colors.white,
                    ),
                  ),
                  AppSpacing.gapH20,

                  // App Name and VNIT subtitle
                  const Text(
                    'College Buddy',
                    style: AppTextStyles.displayLarge,
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH4,
                  Text(
                    'VNIT Nagpur Official Campus Portal',
                    style: AppTextStyles.titleSmall.copyWith(
                      color: AppColors.secondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH24,

                  // Domain Notice Card
                  Container(
                    padding: AppSpacing.paddingMd,
                    decoration: BoxDecoration(
                      color: AppColors.info.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(
                        color: AppColors.info.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.verified_user_outlined,
                            color: AppColors.info, size: 22),
                        AppSpacing.gapW12,
                        Expanded(
                          child: Text(
                            'Access is restricted to official student emails ending in @${AppEnv.allowedEmailDomain}',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.gapH24,

                  // Email Input
                  AppTextField(
                    controller: _emailController,
                    label: 'College Email Address',
                    hint: 'student@${AppEnv.allowedEmailDomain}',
                    prefixIcon: const Icon(Icons.email_outlined),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    validator: Validators.validateCollegeEmail,
                    onFieldSubmitted: (_) => _handleSendOtp(),
                  ),
                  AppSpacing.gapH20,

                  // Submit Button
                  AppButton(
                    label: 'Send Verification Code',
                    isLoading: isLoading,
                    icon: const Icon(Icons.mark_email_read_outlined),
                    onPressed: _handleSendOtp,
                  ),
                  AppSpacing.gapH16,

                  Text(
                    'No passwords required. A 6-digit one-time passcode will be delivered to your inbox.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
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
