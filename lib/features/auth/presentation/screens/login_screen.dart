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

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Sign In fields
  final _signInFormKey = GlobalKey<FormState>();
  final _signInEmailController = TextEditingController();
  final _signInPasswordController = TextEditingController();
  bool _obscureSignInPassword = true;

  // Sign Up fields
  final _signUpFormKey = GlobalKey<FormState>();
  final _signUpEmailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _signInEmailController.dispose();
    _signInPasswordController.dispose();
    _signUpEmailController.dispose();
    super.dispose();
  }

  // ─── Sign In Handler ───
  Future<void> _handleSignIn() async {
    if (!_signInFormKey.currentState!.validate()) return;

    final email = _signInEmailController.text.trim().toLowerCase();
    final password = _signInPasswordController.text;
    final success = await ref
        .read(authControllerProvider.notifier)
        .signInWithPassword(email, password);

    if (mounted && !success) {
      _showErrorSnackBar('Invalid email or password. Please try again.');
    }
  }

  // ─── Sign Up Handler (sends OTP) ───
  Future<void> _handleSignUp() async {
    if (!_signUpFormKey.currentState!.validate()) return;

    final email = _signUpEmailController.text.trim().toLowerCase();
    final success =
        await ref.read(authControllerProvider.notifier).sendSignUpOtp(email);

    if (mounted) {
      if (success) {
        context.push('/otp?email=${Uri.encodeComponent(email)}');
      } else {
        _showErrorSnackBar('Failed to send verification code.');
      }
    }
  }

  // ─── Dev Login Shortcut ───
  Future<void> _handleDevLogin() async {
    final success = await ref
        .read(authControllerProvider.notifier)
        .devLogin();

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Logged in with Dev Account (testuser@students.vnit.ac.in)'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        _showErrorSnackBar('Failed to log in with dev account.');
      }
    }
  }

  void _showErrorSnackBar(String message) {
    final errorState = ref.read(authControllerProvider);
    final msg = errorState.hasError
        ? errorState.error.toString().replaceAll('Exception: ', '')
        : message;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // ─── App Emblem ───
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusXl),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary
                              .withValues(alpha: 0.25),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.school_rounded,
                      size: 44,
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                  AppSpacing.gapH20,

                  const Text(
                    'College Buddy',
                    style: AppTextStyles.displayLarge,
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH4,
                  Text(
                    'VNIT Nagpur Official Campus Portal',
                    style: AppTextStyles.titleSmall.copyWith(
                      color: theme.brightness == Brightness.dark
                          ? AppColors.secondaryLight
                          : AppColors.secondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH24,

                  // ─── Domain Notice ───
                  _buildDomainNotice(theme),
                  AppSpacing.gapH24,

                  // ─── Sign In / Sign Up Tabs ───
                  Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusMd),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      indicator: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusMd),
                      ),
                      labelColor: theme.colorScheme.onPrimary,
                      unselectedLabelColor: theme.colorScheme.onSurface
                          .withValues(alpha: 0.6),
                      labelStyle: AppTextStyles.labelLarge,
                      tabs: const [
                        Tab(text: 'Sign In'),
                        Tab(text: 'Sign Up'),
                      ],
                    ),
                  ),
                  AppSpacing.gapH24,

                  // ─── Tab Content ───
                  AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, _) {
                      return _tabController.index == 0
                          ? _buildSignInForm(isLoading, theme)
                          : _buildSignUpForm(isLoading, theme);
                    },
                  ),

                  AppSpacing.gapH32,

                  // ─── Dev Login Button ───
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : _handleDevLogin,
                    icon: const Icon(Icons.developer_mode, size: 18),
                    label: const Text('Dev Login (Test Account)'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.onSurface
                          .withValues(alpha: 0.5),
                      side: BorderSide(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.15),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Sign In Form ───
  Widget _buildSignInForm(bool isLoading, ThemeData theme) {
    return Form(
      key: _signInFormKey,
      child: Column(
        key: const ValueKey('signIn'),
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextField(
            controller: _signInEmailController,
            label: 'College Email',
            hint: 'student@${AppEnv.allowedEmailDomain}',
            prefixIcon: const Icon(Icons.email_outlined),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: Validators.validateCollegeEmail,
          ),
          AppSpacing.gapH16,
          AppTextField(
            controller: _signInPasswordController,
            label: 'Password',
            hint: 'Enter your password',
            prefixIcon: const Icon(Icons.lock_outline),
            obscureText: _obscureSignInPassword,
            textInputAction: TextInputAction.done,
            suffixIcon: IconButton(
              icon: Icon(
                _obscureSignInPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
              ),
              onPressed: () => setState(
                  () => _obscureSignInPassword = !_obscureSignInPassword),
            ),
            validator: (v) =>
                Validators.validateRequired(v, 'Password'),
            onFieldSubmitted: (_) => _handleSignIn(),
          ),
          AppSpacing.gapH20,
          AppButton(
            label: 'Sign In',
            isLoading: isLoading,
            icon: const Icon(Icons.login_rounded),
            onPressed: _handleSignIn,
          ),
          AppSpacing.gapH12,
          Text(
            'Your session stays active on this device until you sign out.',
            style: AppTextStyles.bodySmall.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ─── Sign Up Form ───
  Widget _buildSignUpForm(bool isLoading, ThemeData theme) {
    return Form(
      key: _signUpFormKey,
      child: Column(
        key: const ValueKey('signUp'),
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextField(
            controller: _signUpEmailController,
            label: 'College Email',
            hint: 'student@${AppEnv.allowedEmailDomain}',
            prefixIcon: const Icon(Icons.email_outlined),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            validator: Validators.validateCollegeEmail,
            onFieldSubmitted: (_) => _handleSignUp(),
          ),
          AppSpacing.gapH20,
          AppButton(
            label: 'Send Verification Code',
            isLoading: isLoading,
            icon: const Icon(Icons.mark_email_read_outlined),
            onPressed: _handleSignUp,
          ),
          AppSpacing.gapH12,
          Text(
            'A 6-digit code will be sent to your email. You\'ll create a password after verification.',
            style: AppTextStyles.bodySmall.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ─── Domain Notice Card ───
  Widget _buildDomainNotice(ThemeData theme) {
    final infoColor = theme.brightness == Brightness.dark
        ? AppColors.infoLight
        : AppColors.info;
    return Container(
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        color: infoColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: infoColor.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, color: infoColor, size: 22),
          AppSpacing.gapW12,
          Expanded(
            child: Text(
              'Access is restricted to official student emails ending in @${AppEnv.allowedEmailDomain}',
              style: AppTextStyles.bodySmall.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
