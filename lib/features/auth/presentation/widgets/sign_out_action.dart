import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import '../auth_controller.dart';

/// Prompts for confirmation and signs out of both dev mode and Supabase Auth.
Future<void> confirmAndSignOut(BuildContext context, WidgetRef ref) async {
  final dangerColor = AppColors.adaptiveDanger(Theme.of(context).brightness);
  final shouldSignOut = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Confirm Sign Out'),
      content: const Text(
        'Are you sure you want to sign out of College Buddy? You will need to sign in again.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: dangerColor),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Sign Out'),
        ),
      ],
    ),
  );

  if (shouldSignOut == true) {
    await ref.read(authControllerProvider.notifier).signOut();
    if (!context.mounted) return;
    final error = ref.read(authControllerProvider).error;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppErrorHandler.message(
              error, 'We couldn’t sign you out. Please try again.'))));
    }
  }
}

/// Compact AppBar action icon for signing out directly from any role dashboard.
class SignOutIconButton extends ConsumerWidget {
  const SignOutIconButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dangerColor = AppColors.adaptiveDanger(Theme.of(context).brightness);
    return IconButton(
      tooltip: 'Sign Out',
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.logout_rounded, size: 19, color: dangerColor),
      onPressed: () => confirmAndSignOut(context, ref),
    );
  }
}

/// Full-width secondary sign-out button shared between Profile and Settings.
class SignOutButton extends ConsumerWidget {
  const SignOutButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dangerColor = AppColors.adaptiveDanger(Theme.of(context).brightness);
    return AppButton(
      label: 'Sign Out',
      variant: AppButtonVariant.secondary,
      icon: Icon(Icons.logout_rounded, size: 18, color: dangerColor),
      onPressed: () => confirmAndSignOut(context, ref),
    );
  }
}
