import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import '../../data/role_id_mapper.dart';
import '../auth_controller.dart';

/// Login form for the Admin / System account (and non-student SC accounts).
///
/// Per AUTH_AND_ROLES_GUIDE.md, position holders (CRs, DRs, TNP Reps, Club
/// Heads, Sports Secretaries) do NOT use this form — they sign in with their
/// regular student email on the Student tab. Their powers come from role
/// rows assigned after signup, not from a separate account.
class RoleLoginForm extends ConsumerStatefulWidget {
  const RoleLoginForm({super.key});

  @override
  ConsumerState<RoleLoginForm> createState() => _RoleLoginFormState();
}

class _RoleLoginFormState extends ConsumerState<RoleLoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (ref.read(authControllerProvider).isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    final success = await ref
        .read(authControllerProvider.notifier)
        .signInWithRoleId(_idController.text, _passwordController.text);

    if (!mounted || success) return;

    final error = ref.read(authControllerProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AuthController.roleLoginErrorMessage(error)),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authControllerProvider).isLoading;
    final theme = Theme.of(context);
    final infoColor = AppColors.adaptiveInfo(theme.brightness);

    return Form(
      key: _formKey,
      child: Column(
        key: const ValueKey('roleLogin'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: AppSpacing.paddingMd,
            decoration: BoxDecoration(
              color: infoColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: infoColor.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.admin_panel_settings_outlined,
                    color: infoColor, size: AppSpacing.xl),
                AppSpacing.gapW12,
                Expanded(
                  child: Text(
                    'System login for the ACM VNIT admin team (and '
                    'non-student SC accounts). Everyone else — students, '
                    'CRs, DRs, club heads — uses the Student tab above.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.gapH20,
          AppTextField(
            controller: _idController,
            label: 'Enter ID',
            hint: 'Enter your ID',
            prefixIcon: const Icon(Icons.badge_outlined),
            enabled: !isLoading,
            textInputAction: TextInputAction.next,
            validator: RoleIdMapper.validate,
          ),
          AppSpacing.gapH16,
          AppTextField(
            controller: _passwordController,
            label: 'Enter Password',
            hint: 'Enter your password',
            prefixIcon: const Icon(Icons.lock_outline),
            obscureText: _obscurePassword,
            enabled: !isLoading,
            textInputAction: TextInputAction.done,
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              onPressed: isLoading
                  ? null
                  : () => setState(() => _obscurePassword = !_obscurePassword),
            ),
            validator: (v) => Validators.validateRequired(v, 'Password'),
            onFieldSubmitted: (_) => _handleLogin(),
          ),
          AppSpacing.gapH20,
          AppButton(
            label: 'Login',
            isLoading: isLoading,
            icon: const Icon(Icons.login_rounded),
            onPressed: _handleLogin,
          ),
        ],
      ),
    );
  }
}
