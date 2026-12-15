import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:college_buddy/core/widgets/acm_credit.dart';
import 'package:college_buddy/features/about/about_screen.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/env/app_env.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_logo.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import '../auth_controller.dart';
import '../widgets/role_login_form.dart';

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

  // Admin panel visibility
  bool _showAdminLogin = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _maybeShowOAuthFailure();
  }

  /// On web, a rejected OAuth callback lands back on this screen with error
  /// query params (e.g. the college-email domain rule refusing a personal
  /// Google account). Surface it instead of failing silently.
  void _maybeShowOAuthFailure() {
    if (!kIsWeb) return;
    final params = Uri.base.queryParameters;
    final reason =
        (params['error_description'] ?? params['error'] ?? '').trim();
    if (reason.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lower = reason.toLowerCase();
      final message = lower.contains('domain') || lower.contains('email')
          ? AuthController.googleLoginErrorMessage(null)
          : 'Sign-in did not complete. Try again.';
      _showErrorSnackBar(message);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _signInEmailController.dispose();
    _signInPasswordController.dispose();
    _signUpEmailController.dispose();
    super.dispose();
  }

  // ─── Sign In ───────────────────────────────────────────────────────────────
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

  // ─── Sign In: College Google ────────────────────────────────────────────────
  Future<void> _handleGoogleSignIn() async {
    final success = await ref
        .read(authControllerProvider.notifier)
        .signInWithCollegeGoogle();
    if (mounted && !success) {
      _showErrorSnackBar(AuthController.googleLoginErrorMessage(
          ref.read(authControllerProvider).error));
    }
  }

  // ─── Sign Up ───────────────────────────────────────────────────────────────
  Future<void> _handleSignUp() async {
    if (!_signUpFormKey.currentState!.validate()) return;

    final email = _signUpEmailController.text.trim().toLowerCase();
    final success =
        await ref.read(authControllerProvider.notifier).sendMagicLink(email);

    if (mounted) {
      if (success) {
        context.push('/otp?email=${Uri.encodeComponent(email)}');
      } else {
        _showErrorSnackBar('Failed to send sign-in link.');
      }
    }
  }

  // ─── Forgot Password ───────────────────────────────────────────────────────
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
            style: TextStyle(
                color: colorScheme.onSurface, fontWeight: FontWeight.bold),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enter your registered VNIT email. We will send a '
                  'magic link — tap it to reset your password.',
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
                style: TextStyle(
                    color: AppColors.adaptiveTextSecondary(brightness)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
              ),
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(
                    dialogCtx, resetEmailController.text.trim().toLowerCase());
              },
              child: const Text('Send Link'),
            ),
          ],
        );
      },
    );

    if (emailToReset == null || !mounted) return;

    final success = await ref
        .read(authControllerProvider.notifier)
        .sendMagicLink(emailToReset, createUser: false);

    if (!mounted) return;

    final error = ref.read(authControllerProvider).error;
    final feedback = AppErrorHandler.message(error, AppErrorHandler.recovery);
    if (!success && feedback != AppErrorHandler.recovery) {
      _showErrorSnackBar(feedback);
      return;
    }
    context
        .push('/otp?email=${Uri.encodeComponent(emailToReset)}&recovery=true');
  }

  void _showErrorSnackBar(String message) {
    final msg = AppErrorHandler.message(
        ref.read(authControllerProvider).error, message);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  // ─── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;
    final theme = Theme.of(context);

    final brightness = theme.brightness;
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLogo(width: 142),
                  AppSpacing.gapH12,
                  const Text('College Buddy',
                      style: AppTextStyles.displayMedium),
                  AppSpacing.gapH4,
                  Text('VNIT Nagpur Official Campus Portal',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelMedium
                          .copyWith(color: AppColors.accentInk(brightness))),
                  AppSpacing.gapH24,
                  CampusTabs(
                      controller: _tabController,
                      inset: 0,
                      tabs: const [Text('Sign In'), Text('Sign Up')]),
                  AppSpacing.gapH16,
                  // ── Form body ────────────────────────────────────────────
                  AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, _) {
                      return _tabController.index == 0
                          ? _buildSignInForm(isLoading, theme)
                          : _buildSignUpForm(isLoading, theme);
                    },
                  ),

                  // ── Admin / System login (hidden by default) ─────────────
                  const SizedBox(height: 24),
                  _buildAdminLoginSection(theme, borderColor, textSecondary),
                  AppSpacing.gapH16,
                  TextButton(
                    onPressed: () {
                      FocusScope.of(context).unfocus();
                      AboutScreen.open(context);
                    },
                    child: const AcmCredit(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── Admin login section ───────────────────────────────────────────────────

  Widget _buildAdminLoginSection(
    ThemeData theme,
    Color borderColor,
    Color textSecondary,
  ) {
    return Column(
      children: [
        // Subtle toggle link
        GestureDetector(
          key: const Key('adminLoginToggle'),
          onTap: () => setState(() => _showAdminLogin = !_showAdminLogin),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _showAdminLogin ? 'Hide system login' : 'Admin / System login',
                style: TextStyle(
                  fontSize: 12,
                  color: textSecondary,
                  decoration: TextDecoration.underline,
                  decorationColor: textSecondary,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                _showAdminLogin
                    ? Icons.keyboard_arrow_up
                    : Icons.keyboard_arrow_down,
                size: 14,
                color: textSecondary,
              ),
            ],
          ),
        ),

        // Collapsible admin panel
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: _showAdminLogin
              ? Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: borderColor),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header label
                        const Row(
                          children: [
                            Icon(
                              Icons.admin_panel_settings_outlined,
                              size: 16,
                              color: AppColors.danger,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Admin / System Login',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'For authorized administrators only. '
                          'CRs, DRs, Club Heads, and SC members sign in '
                          'with their regular student email above.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.adaptiveTextSecondary(
                                theme.brightness),
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const RoleLoginForm(),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  // ─── Sign In form ──────────────────────────────────────────────────────────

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
            validator: (v) => Validators.validateRequired(v, 'Password'),
            onFieldSubmitted: (_) => _handleSignIn(),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: isLoading ? null : _handleForgotPassword,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor:
                    AppColors.adaptiveTextSecondary(theme.brightness),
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
          const Center(child: Text('or')),
          AppSpacing.gapH12,
          AppButton(
            label: 'Continue with College Google',
            variant: AppButtonVariant.secondary,
            icon: const Icon(Icons.school_outlined),
            isLoading: isLoading,
            onPressed: _handleGoogleSignIn,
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

  // ─── Sign Up form ──────────────────────────────────────────────────────────

  Widget _buildSignUpForm(bool isLoading, ThemeData theme) {
    return Form(
      key: _signUpFormKey,
      child: Column(
        key: const ValueKey('signUp'),
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDomainNotice(theme),
          AppSpacing.gapH16,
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
            label: 'Send Sign-In Link',
            isLoading: isLoading,
            icon: const Icon(Icons.mark_email_read_outlined),
            onPressed: _handleSignUp,
          ),
          AppSpacing.gapH12,
          Text(
            'A magic link will be sent to your email. '
            'Tap it to verify your address and create a password.',
            style: AppTextStyles.bodySmall.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ─── Domain notice ─────────────────────────────────────────────────────────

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
              'Access is restricted to official student emails ending in '
              '@${AppEnv.allowedEmailDomain}',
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
