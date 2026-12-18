import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Resolves the active department ID from [availableDeptIds] and an optional
/// [selectedDeptId], preferring [selectedDeptId] -> [profileDeptId] -> first.
String? resolveActiveDeptId({
  required List<String> availableDeptIds,
  String? selectedDeptId,
  String? profileDeptId,
}) {
  if (selectedDeptId != null && availableDeptIds.contains(selectedDeptId)) {
    return selectedDeptId;
  }
  if (profileDeptId != null && availableDeptIds.contains(profileDeptId)) {
    return profileDeptId;
  }
  return availableDeptIds.firstOrNull ?? profileDeptId;
}

/// Horizontal chip switcher shown when a dept council member holds roles in
/// more than one department.
class DeptSwitcherBar extends StatelessWidget {
  const DeptSwitcherBar({
    super.key,
    required this.departmentIds,
    required this.activeDepartmentId,
    required this.deptCodeById,
    required this.onSelected,
  });

  final List<String> departmentIds;
  final String? activeDepartmentId;
  final Map<String, String> deptCodeById;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    if (departmentIds.length <= 1) return const SizedBox.shrink();

    return SizedBox(
      height: 44,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 4,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: departmentIds.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final id = departmentIds[index];
          final label = deptCodeById[id] ?? id;
          return ChoiceChip(
            label: Text(label),
            selected: id == activeDepartmentId,
            onSelected: (_) => onSelected(id),
          );
        },
      ),
    );
  }
}
