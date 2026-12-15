import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';

Future<void> confirmAndRemoveDeptMember({
  required BuildContext context,
  required WidgetRef ref,
  required DrMemberAssignment assignment,
  required String roleLabel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Remove Appointment?'),
      content: Text(
        'Remove ${assignment.fullName} (${assignment.rollNo}) from $roleLabel?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text(
            'Remove',
            style: TextStyle(color: AppColors.danger),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await ref.read(drActionsProvider).removeMember(assignment.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Removed ${assignment.fullName} from $roleLabel')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppErrorHandler.message(
              e, 'We couldn’t confirm the removal. Refresh the roster.')),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }
}

/// Reusable appointment slot row styled consistently with CouncilDepartmentsTab.
class MemberAppointmentRow extends StatelessWidget {
  const MemberAppointmentRow({
    super.key,
    required this.slotLabel,
    required this.accentColor,
    required this.assignment,
    required this.onAppointOrChange,
    this.onRemove,
  });

  final String slotLabel;
  final Color accentColor;
  final DrMemberAssignment? assignment;
  final VoidCallback onAppointOrChange;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final isEmpty = assignment == null;

    return Row(
      children: [
        Container(
          constraints: const BoxConstraints(minWidth: 56),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
          ),
          alignment: Alignment.center,
          child: Text(
            slotLabel,
            style: AppTextStyles.labelSmall.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        AppSpacing.gapW12,
        Expanded(
          child: isEmpty
              ? Text(
                  'Not appointed',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            assignment!.fullName,
                            style: AppTextStyles.titleSmall.copyWith(
                              color: textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (assignment!.classSection != null &&
                            assignment!.classSection!.isNotEmpty) ...[
                          AppSpacing.gapW8,
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.adaptiveSurfaceVariant(brightness),
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusXs),
                            ),
                            child: Text(
                              'Sec ${assignment!.classSection}',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      assignment!.rollNo,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
        ),
        if (!isEmpty && onRemove != null)
          IconButton(
            icon: Icon(
              Icons.person_remove_outlined,
              size: 18,
              color: AppColors.adaptiveDanger(brightness),
            ),
            tooltip: 'Remove $slotLabel',
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
          ),
        TextButton(
          onPressed: onAppointOrChange,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          child: Text(
            isEmpty ? 'Appoint' : 'Change',
            style: AppTextStyles.labelMedium.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
