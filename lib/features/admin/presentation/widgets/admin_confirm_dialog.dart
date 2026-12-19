import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Prompts for explicit confirmation before performing sensitive add, update,
/// or delete operations in the Admin Dashboard.
Future<bool> confirmAdminAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool isDestructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) {
      final brightness = Theme.of(dialogCtx).brightness;
      final primaryColor = Theme.of(dialogCtx).colorScheme.primary;
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        title: Row(
          children: [
            Icon(
              isDestructive
                  ? Icons.warning_amber_rounded
                  : Icons.verified_user_outlined,
              size: 20,
              color: isDestructive ? AppColors.danger : primaryColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: AppColors.adaptiveTextPrimary(brightness),
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: TextStyle(
            fontSize: 13,
            color: AppColors.adaptiveTextSecondary(brightness),
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: AppColors.adaptiveTextSecondary(brightness),
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isDestructive ? AppColors.danger : primaryColor,
              foregroundColor: isDestructive
                  ? Colors.white
                  : Theme.of(dialogCtx).colorScheme.onPrimary,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result == true;
}
