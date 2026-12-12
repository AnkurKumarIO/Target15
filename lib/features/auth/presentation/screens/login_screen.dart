import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/core/env/app_env.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import '../../../roles/presentation/role_provider.dart';
import '../../data/dev_auth_provider.dart';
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

    final email    = _signInEmailController.text.trim().toLowerCase();
    final password = _signInPasswordController.text;
    final success  = await ref
        .read(authControllerProvider.notifier)
        .signInWithPassword(email, password);

    if (mounted && !success) {
      _showErrorSnackBar('Invalid email or password. Please try again.');
    }
  }

  // ─── Sign Up ───────────────────────────────────────────────────────────────
  Future<void> _handleSignUp() async {
    if (!_signUpFormKey.currentState!.validate()) return;

    final email   = _signUpEmailController.text.trim().toLowerCase();
    final success = await ref
        .read(authControllerProvider.notifier)
        .sendMagicLink(email);

    if (mounted) {
      if (success) {
        context.push('/otp?email=${Uri.encodeComponent(email)}');
      } else {
        _showErrorSnackBar('Failed to send sign-in link.');
      }
    }
  }

  // ─── Dev Login ─────────────────────────────────────────────────────────────
  Future<void> _handleDevLogin() async {
    final success =
        await ref.read(authControllerProvider.notifier).devLogin();

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Logged in with Dev Account (testuser@students.vnit.ac.in)'),
          backgroundColor: AppColors.success,
        ),
      );
    } else if (mounted) {
      _showErrorSnackBar('Failed to log in with dev account.');
    }
  }

  Future<void> _handleDevCrLogin() async {
    final success = await ref
        .read(authControllerProvider.notifier)
        .devLogin(role: DevPreviewRole.cr);

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Logged in with Dev CR Account ($devCrEmail)'),
          backgroundColor: AppColors.success,
        ),
      );
    } else if (mounted) {
      _showErrorSnackBar('Failed to log in with dev CR account.');
    }
  }

  Future<void> _handleDevClubHeadLogin() async {
    final success = await ref
        .read(authControllerProvider.notifier)
        .devLogin(role: DevPreviewRole.clubHead);

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Logged in with Dev Club Head Account ($devClubHeadEmail)'),
          backgroundColor: AppColors.success,
        ),
      );
      if (mounted) context.go(AppRoutes.clubs);
    } else if (mounted) {
      _showErrorSnackBar('Failed to log in with dev Club Head account.');
    }
  }

  Future<void> _handleDevSportsSecLogin() async {
    final success = await ref
        .read(authControllerProvider.notifier)
        .devLogin(role: DevPreviewRole.sportsSecretary);

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Logged in with Dev Sports Sec Account ($devSportsSecEmail)',
          ),
          backgroundColor: AppColors.success,
        ),
      );
      if (mounted) context.go(AppRoutes.academics);
    } else if (mounted) {
      _showErrorSnackBar('Failed to log in with dev Sports Sec account.');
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
        final dialogTheme  = Theme.of(dialogCtx);
        final colorScheme  = dialogTheme.colorScheme;
        final brightness   = dialogTheme.brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            side: BorderSide(
                color: AppColors.adaptiveBorder(brightness)),
          ),
          title: Text(
            'Reset Password',
            style: TextStyle(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.bold),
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
                    dialogCtx,
                    resetEmailController.text
                        .trim()
                        .toLowerCase());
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

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sign-in link sent to $emailToReset'),
          backgroundColor: AppColors.success,
        ),
      );
      context.push('/otp?email=${Uri.encodeComponent(emailToReset)}');
    } else {
      _showErrorSnackBar(
          'Failed to send link. Please ensure your email is registered.');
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

  // ─── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final authState  = ref.watch(authControllerProvider);
    final isLoading  = authState.isLoading;
    final theme      = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor   = AppColors.adaptiveBorder(brightness);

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
                  // ── Logo ────────────────────────────────────────────────
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: colorScheme.primary,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: colorScheme.primary
                              .withValues(alpha: 0.14),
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
                    style: AppTextStyles.titleSmall
                        .copyWith(color: textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  AppSpacing.gapH24,

                  // ── Domain notice ────────────────────────────────────────
                  _buildDomainNotice(theme),
                  const SizedBox(height: 24),

                  // ── Sign In / Sign Up tab bar ────────────────────────────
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

                  // ── Form body ────────────────────────────────────────────
                  AnimatedBuilder(
                    animation: _tabController,
                    builder: (context, _) {
                      return _tabController.index == 0
                          ? _buildSignInForm(isLoading, theme)
                          : _buildSignUpForm(isLoading, theme);
                    },
                  ),
                  const SizedBox(height: 28),

                  // ── Dev login ────────────────────────────────────────────
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : _handleDevLogin,
                    icon: Icon(Icons.developer_mode,
                        size: 18, color: colorScheme.onSurface),
                    label: Text(
                      'Dev Login (Test Account)',
                      style:
                          TextStyle(color: colorScheme.onSurface),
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
                  AppSpacing.gapH8,
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : _handleDevSportsSecLogin,
                    icon: Icon(Icons.sports_outlined,
                        size: 18, color: colorScheme.onSurface),
                    label: Text(
                      'Dev Sports Sec Login ($devSportsSecEmail)',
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
                  AppSpacing.gapH8,
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : _handleDevCrLogin,
                    icon: Icon(Icons.assignment_ind_outlined,
                        size: 18, color: colorScheme.onSurface),
                    label: Text(
                      'Dev CR Login ($devCrEmail)',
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
                  AppSpacing.gapH8,
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : _handleDevSportsSecLogin,
                    icon: Icon(Icons.sports_outlined,
                        size: 18, color: colorScheme.onSurface),
                    label: Text(
                      'Dev Sports Sec Login ($devSportsSecEmail)',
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
                  AppSpacing.gapH8,
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : _handleDevClubHeadLogin,
                    icon: Icon(Icons.workspace_premium_outlined,
                        size: 18, color: colorScheme.onSurface),
                    label: Text(
                      'Dev Club Head Login ($devClubHeadEmail)',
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
                  AppSpacing.gapH8,
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : _handleDevSportsSecLogin,
                    icon: Icon(Icons.sports_outlined,
                        size: 18, color: colorScheme.onSurface),
                    label: Text(
                      'Dev Sports Sec Login ($devSportsSecEmail)',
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

                  // ── Admin / System login (hidden by default) ─────────────
                  const SizedBox(height: 32),
                  _buildAdminLoginSection(theme, borderColor, textSecondary),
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
                _showAdminLogin
                    ? 'Hide system login'
                    : 'Admin / System login',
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
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(color: borderColor),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header label
                        const Row(
                          children: [
                            const Icon(
                              Icons.admin_panel_settings_outlined,
                              size: 16,
                              color: AppColors.danger,
                            ),
                            SizedBox(width: 8),
                            const Text(
                              'Admin / System Login',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'For ACM VNIT system administrators only. '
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
              onPressed: () => setState(() =>
                  _obscureSignInPassword = !_obscureSignInPassword),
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
                foregroundColor: AppColors.adaptiveTextSecondary(
                    theme.brightness),
                padding:
                    const EdgeInsets.symmetric(vertical: 4),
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

  // ─── Sign Up form ──────────────────────────────────────────────────────────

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
