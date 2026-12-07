import 'package:flutter/material.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';

/// Login form for official position holders (Step 1 UI placeholder).
class RoleLoginForm extends StatefulWidget {
  const RoleLoginForm({super.key});

  @override
  State<RoleLoginForm> createState() => _RoleLoginFormState();
}

class _RoleLoginFormState extends State<RoleLoginForm> {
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

  void _handleLogin() {
    if (!_formKey.currentState!.validate()) return;

    // TODO: Authenticate official position holder using _idController.text.trim() and _passwordController.text in the next step.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Role login coming soon'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                    'Sign in with the ID and password assigned to your official campus position.',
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
            textInputAction: TextInputAction.next,
            validator: (v) => Validators.validateRequired(v, 'ID'),
          ),
          AppSpacing.gapH16,
          AppTextField(
            controller: _passwordController,
            label: 'Enter Password',
            hint: 'Enter your password',
            prefixIcon: const Icon(Icons.lock_outline),
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
            validator: (v) => Validators.validateRequired(v, 'Password'),
            onFieldSubmitted: (_) => _handleLogin(),
          ),
          AppSpacing.gapH20,
          AppButton(
            label: 'Login',
            icon: const Icon(Icons.login_rounded),
            onPressed: _handleLogin,
          ),
        ],
      ),
    );
  }
}
