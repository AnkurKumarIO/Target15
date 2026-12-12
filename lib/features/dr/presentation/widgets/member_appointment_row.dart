import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/features/council/presentation/widgets/user_search_delegate.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';

/// Opens user search (just like Admin/SC appointing DRs), resolves an optional
/// class section when multiple sections exist in [targetYear], and saves the slot.
Future<void> pickAndAppointDeptMember({
  required BuildContext context,
  required WidgetRef ref,
  required String departmentId,
  required String post,
  required String roleLabel,
  required List<DrMemberAssignment> existingSamePost,
  List<ClassModel> classesForYear = const [],
  int? targetYear,
  DrMemberAssignment? replaceAssignment,
}) async {
  final picked = await showSearch<ProfileModel?>(
    context: context,
    delegate: UserSearchDelegate(ref),
  );
  if (picked == null || !context.mounted) return;

  final duplicate = existingSamePost.any(
    (m) => m.userId == picked.id && m.id != replaceAssignment?.id,
  );
  if (duplicate) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${picked.fullName ?? 'Student'} already holds a $roleLabel slot.',
        ),
        backgroundColor: AppColors.warning,
      ),
    );
    return;
  }

  ClassModel? chosenClass;
  if (classesForYear.length == 1) {
    chosenClass = classesForYear.first;
  } else if (classesForYear.length > 1) {
    chosenClass = await _pickClassSectionDialog(
      context: context,
      classes: classesForYear,
      preferredClassId: picked.classId ?? replaceAssignment?.classId,
      studentName: picked.fullName ?? 'Student',
      roleLabel: roleLabel,
    );
    if (chosenClass == null || !context.mounted) return;
  }

  try {
    await ref.read(drActionsProvider).appointMember(
          departmentId: departmentId,
          profile: picked,
          post: post,
          assignedClass: chosenClass,
          targetYear: targetYear,
          replaceAssignmentId: replaceAssignment?.id,
        );
    if (context.mounted) {
      final secSuffix = chosenClass != null ? ' (Sec ${chosenClass.section})' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${picked.fullName ?? 'Student'} appointed as $roleLabel$secSuffix',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not appoint member: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }
}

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
        SnackBar(content: Text('Removed ${assignment.fullName} from $roleLabel')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to remove member: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }
}

Future<ClassModel?> _pickClassSectionDialog({
  required BuildContext context,
  required List<ClassModel> classes,
  required String? preferredClassId,
  required String studentName,
  required String roleLabel,
}) {
  return showDialog<ClassModel>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text('Select Class for $roleLabel'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            'Choose which section $studentName will represent:',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.adaptiveTextSecondary(Theme.of(ctx).brightness),
            ),
          ),
        ),
        ...classes.map((cls) {
          final isPreferred = cls.id == preferredClassId;
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, cls),
            child: Row(
              children: [
                Icon(
                  isPreferred
                      ? Icons.check_circle_outline
                      : Icons.class_outlined,
                  size: 18,
                  color: Theme.of(ctx).colorScheme.primary,
                ),
                AppSpacing.gapW12,
                Text(
                  'Year ${cls.year} – Section ${cls.section}'
                  '${isPreferred ? ' (Student section)' : ''}',
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight:
                        isPreferred ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    ),
  );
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
