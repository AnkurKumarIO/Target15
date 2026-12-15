import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import '../role_provider.dart';

/// Unified top-bar toggle button used across every role dashboard (Admin,
/// Council, DR, CR, Club Head) to return to the normal student interface with
/// all elevated UI and extra settings hidden.
class StudentViewButton extends ConsumerWidget {
  const StudentViewButton({super.key, this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textSecondary = AppColors.adaptiveTextSecondary(
      Theme.of(context).brightness,
    );
    void switchToStudent() {
      ref.read(clubHeadViewModeProvider.notifier).state = false;
      ref.read(activeClubRoleTypeProvider.notifier).state = '';
      ref.read(activeDashboardProvider.notifier).state = null;
      ref.read(studentViewModeProvider.notifier).state = true;
      context.go(AppRoutes.mainPage);
    }

    if (compact) {
      return IconButton(
        tooltip: 'Student View',
        onPressed: switchToStudent,
        icon: const Icon(Icons.switch_account_outlined),
      );
    }
    return TextButton.icon(
      onPressed: switchToStudent,
      icon: Icon(
        Icons.switch_account_outlined,
        size: 16,
        color: textSecondary,
      ),
      label: Text(
        'Student',
        style: TextStyle(fontSize: 12, color: textSecondary),
      ),
    );
  }
}
