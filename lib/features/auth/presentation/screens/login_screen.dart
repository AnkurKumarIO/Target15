import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/env/app_env.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import '../auth_controller.dart';
import '../widgets/role_login_form.dart';

enum _LoginMode { student, role }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  _LoginMode _loginMode = _LoginMode.student;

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

  // ─── Forgot Password Handler ───
  Future<void> _handleForgotPassword() async {
    final resetEmailController = TextEditingController(
      text: _signInEmailController.text.trim(),
    );
    final formKey = GlobalKey<FormState>();

    final emailToReset = await showDialog<String>(
      context: context,
      builder: (dialogCtx) {
        final dialogTheme = Theme.of(dialogCtx);
        final colorScheme = dialogTheme.colorScheme;
        final brightness = dialogTheme.brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: BorderSide(color: AppColors.adaptiveBorder(brightness)),
          ),
          title: Text(
            'Reset Password',
            style: TextStyle(color: colorScheme.onSurface, fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enter your registered VNIT email. We will send a 6-digit verification code to reset your password.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.adaptiveTextSecondary(brightness),
                  ),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: resetEmailController,
                  label: 'College Email',
                  hint: 'student@${AppEnv.allowedEmailDomain}',
                  prefixIcon: const Icon(Icons.email_outlined),
                  keyboardType: TextInputType.emailAddress,
                  validator: Validators.validateCollegeEmail,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(
                'Cancel',
                style: TextStyle(color: AppColors.adaptiveTextSecondary(brightness)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
              ),
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogCtx, resetEmailController.text.trim().toLowerCase());
              },
              child: const Text('Send Code'),
            ),
          ],
        );
      },
    );

    if (emailToReset == null || !mounted) return;

    final success = await ref
        .read(authControllerProvider.notifier)
        .sendPasswordResetOtp(emailToReset);

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification code sent to $emailToReset'),
          backgroundColor: AppColors.success,
        ),
      );
      context.push('/otp?email=${Uri.encodeComponent(emailToReset)}');
    } else {
      _showErrorSnackBar('Failed to send reset code. Please ensure your email is registered.');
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
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: colorScheme.primary,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: colorScheme.primary.withValues(alpha: 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.school_rounded,
                      size: 44,
                      color: colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'College Buddy',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'VNIT Nagpur Official Campus Portal',
                    style: AppTextStyles.titleSmall.copyWith(
                      color: textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH24,
                  _buildModeSelector(colorScheme, borderColor, textSecondary),
                  AppSpacing.gapH24,
                  if (_loginMode == _LoginMode.student) ...[
                    _buildDomainNotice(theme),
                    const SizedBox(height: 24),
                    Container(
                      decoration: BoxDecoration(
                        color: colorScheme.surface,
                        border: Border.all(color: borderColor),
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusMd),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        indicator: BoxDecoration(
                          color: colorScheme.primary,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                        labelColor: colorScheme.onPrimary,
                        unselectedLabelColor: textSecondary,
                        labelStyle: AppTextStyles.labelLarge,
                        tabs: const [
                          Tab(text: 'Sign In'),
                          Tab(text: 'Sign Up'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    AnimatedBuilder(
                      animation: _tabController,
                      builder: (context, _) {
                        return _tabController.index == 0
                            ? _buildSignInForm(isLoading, theme)
                            : _buildSignUpForm(isLoading, theme);
                      },
                    ),
                    const SizedBox(height: 28),
                    OutlinedButton.icon(
                      onPressed: isLoading ? null : _handleDevLogin,
                      icon: Icon(Icons.developer_mode,
                          size: 18, color: colorScheme.onSurface),
                      label: Text(
                        'Dev Login (Test Account)',
                        style: TextStyle(color: colorScheme.onSurface),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.onSurface,
                        side: BorderSide(color: borderColor),
                        backgroundColor: colorScheme.surface,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                      ),
                    ),
                  ] else
                    const RoleLoginForm(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Student / Role Selector ───
  Widget _buildModeSelector(
    ColorScheme colorScheme,
    Color borderColor,
    Color textSecondary,
  ) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<_LoginMode>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment<_LoginMode>(
            value: _LoginMode.student,
            label: Text('Student'),
          ),
          ButtonSegment<_LoginMode>(
            value: _LoginMode.role,
            label: Text('Role'),
          ),
        ],
        selected: {_loginMode},
        onSelectionChanged: (selection) {
          setState(() => _loginMode = selection.first);
        },
        style: SegmentedButton.styleFrom(
          backgroundColor: colorScheme.surface,
          selectedBackgroundColor: colorScheme.primary,
          selectedForegroundColor: colorScheme.onPrimary,
          foregroundColor: textSecondary,
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          textStyle: AppTextStyles.labelLarge,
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
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: isLoading ? null : _handleForgotPassword,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppColors.adaptiveTextSecondary(theme.brightness),
                padding: const EdgeInsets.symmetric(vertical: 4),
              ),
              child: const Text('Forgot password?'),
            ),
          ),
          AppSpacing.gapH12,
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
