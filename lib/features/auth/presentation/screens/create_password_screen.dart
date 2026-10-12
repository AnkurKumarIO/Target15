import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import '../auth_controller.dart';

/// Screen shown after OTP verification — the user creates their app password.
/// On success, the router's redirect logic will push them to onboarding / home.
class CreatePasswordScreen extends ConsumerStatefulWidget {
  const CreatePasswordScreen({super.key});

  @override
  ConsumerState<CreatePasswordScreen> createState() =>
      _CreatePasswordScreenState();
}

class _CreatePasswordScreenState extends ConsumerState<CreatePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleCreatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    final password = _passwordController.text;
    final success = await ref
        .read(authControllerProvider.notifier)
        .createPassword(password);

    if (mounted) {
      if (success) {
        // Password set — the router redirect will now push to onboarding/home
        // Force a navigation to trigger the redirect check
        // We don't need to navigate manually — the authStateChange listener
        // on the router will re-evaluate. But just in case, trigger it:
      } else {
        final errorState = ref.read(authControllerProvider);
        final msg = errorState.hasError
            ? errorState.error.toString().replaceAll('Exception: ', '')
            : 'Failed to set password. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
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

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Shield icon
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.shield_outlined,
                        size: 36,
                        color: theme.brightness == Brightness.dark
                            ? AppColors.successLight
                            : AppColors.success,
                      ),
                    ),
                    AppSpacing.gapH20,

                    const Text(
                      'Create Your Password',
                      style: AppTextStyles.displayMedium,
                      textAlign: TextAlign.center,
                    ),
                    AppSpacing.gapH8,
                    Text(
                      'This password will be used to sign in on this and other devices. Your session will stay active until you sign out.',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.7),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    AppSpacing.gapH32,

                    // Password
                    AppTextField(
                      controller: _passwordController,
                      label: 'New Password',
                      hint: 'At least 8 characters',
                      prefixIcon: const Icon(Icons.lock_outline),
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                        ),
                        onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword),
                      ),
                      validator: Validators.validatePassword,
                    ),
                    AppSpacing.gapH16,

                    // Confirm Password
                    AppTextField(
                      controller: _confirmController,
                      label: 'Confirm Password',
                      hint: 'Re-enter your password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      obscureText: _obscureConfirm,
                      textInputAction: TextInputAction.done,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                        ),
                        onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm),
                      ),
                      validator: (v) => Validators.validateConfirmPassword(
                          v, _passwordController.text),
                      onFieldSubmitted: (_) => _handleCreatePassword(),
                    ),
                    AppSpacing.gapH12,

                    // Password requirements hint
                    Container(
                      width: double.infinity,
                      padding: AppSpacing.paddingSm,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Password requirements:',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                          AppSpacing.gapH4,
                          _buildRequirement('At least 8 characters'),
                          _buildRequirement('One uppercase letter (A–Z)'),
                          _buildRequirement('One lowercase letter (a–z)'),
                          _buildRequirement('One number (0–9)'),
                        ],
                      ),
                    ),
                    AppSpacing.gapH24,

                    // Submit
                    AppButton(
                      label: 'Create Password & Continue',
                      isLoading: isLoading,
                      icon: const Icon(Icons.check_circle_outline),
                      onPressed: _handleCreatePassword,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRequirement(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 14,
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.4),
          ),
          AppSpacing.gapW8,
          Text(
            text,
            style: AppTextStyles.bodySmall.copyWith(
              color: Theme.of(context).colorScheme.onSurface
                  .withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}
