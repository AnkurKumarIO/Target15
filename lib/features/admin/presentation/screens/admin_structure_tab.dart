import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/admin_providers.dart';
import '../../data/admin_repository.dart';
import '../widgets/admin_confirm_dialog.dart';
import '../../../../features/profile/domain/department_model.dart';
import '../../../../features/profile/domain/class_model.dart';

class AdminStructureTab extends ConsumerWidget {
  const AdminStructureTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deptsAsync = ref.watch(adminDepartmentsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return deptsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
          message: AppErrorHandler.message(e, 'We couldn’t load departments.'),
          onRetry: () => ref.invalidate(adminDepartmentsProvider)),
      data: (depts) => RefreshIndicator(
        color: colorScheme.primary,
        onRefresh: () async => ref.invalidate(adminDepartmentsProvider),
        child: CustomScrollView(
          slivers: [
            // ── Header ───────────────────────────────────────────────────
            SliverToBoxAdapter(
                child: CampusHeader(
                    margin: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    icon: Icons.account_balance_outlined,
                    title: 'Departments',
                    subtitle: '${depts.length} departments · Class sections',
                    action: FilledButton.icon(
                        onPressed: () => _showDeptDialog(context, ref),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Dept'),
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.bannerGold(
                                Theme.of(context).brightness),
                            foregroundColor: AppColors.primary,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12))))),
            if (depts.isEmpty)
              const SliverFillRemaining(
                child: EmptyView(
                  icon: Icons.business_outlined,
                  title: 'No Departments',
                  subtitle: 'Tap "Add Dept" to create the first department.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                sliver: SliverList.separated(
                  itemCount: depts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) =>
                      _DeptStructureCard(dept: depts[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Create department dialog ──────────────────────────────────────────────

  void _showDeptDialog(BuildContext context, WidgetRef ref,
      [DepartmentModel? existing]) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            existing == null ? 'Add Department' : 'Edit Department',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Full Name *',
                    hintText: 'e.g. Computer Science and Engineering',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Name is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Short Code *',
                    hintText: 'e.g. CSE',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Code is required'
                      : null,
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
                backgroundColor: Theme.of(dialogCtx).colorScheme.primary,
                foregroundColor: Theme.of(dialogCtx).colorScheme.onPrimary,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final deptName = nameCtrl.text.trim();
                final deptCode = codeCtrl.text.trim().toUpperCase();
                final confirmed = await confirmAdminAction(
                  dialogCtx,
                  title: existing == null
                      ? 'Confirm Add Department'
                      : 'Confirm Update Department',
                  message: existing == null
                      ? 'Add department "$deptName ($deptCode)" to the institute structure?'
                      : 'Save changes to "$deptName ($deptCode)"?',
                  confirmLabel: existing == null ? 'Confirm Add' : 'Confirm Save',
                );
                if (!confirmed) return;
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                try {
                  if (existing == null) {
                    await ref.read(adminRepositoryProvider).createDepartment(
                          name: deptName,
                          code: deptCode,
                        );
                  } else {
                    await ref.read(adminRepositoryProvider).updateDepartment(
                          id: existing.id,
                          name: deptName,
                          code: deptCode,
                        );
                  }
                  ref.invalidate(adminDepartmentsProvider);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(existing == null
                            ? '$deptName created.'
                            : 'Department updated.'),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(AppErrorHandler.message(e,
                            'We couldn’t save this department. Please try again.',
                            duplicate:
                                'A department with these details already exists.')),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                  }
                }
              },
              child: Text(existing == null ? 'Create' : 'Save'),
            ),
          ],
        );
      },
    );
  }
}

// ── Department card with class sections ──────────────────────────────────────

class _DeptStructureCard extends ConsumerWidget {
  const _DeptStructureCard({required this.dept});
  final DepartmentModel dept;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final classesAsync = ref.watch(adminClassesProvider(dept.id));
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Dept header ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    dept.code,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dept.name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                ),
                // Add class section button
                IconButton(
                  icon: Icon(Icons.add_circle_outline,
                      size: 18, color: colorScheme.primary),
                  tooltip: 'Add class section',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _showAddClassDialog(context, ref, dept.id),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: borderColor),

          // ── Class sections ─────────────────────────────────────────────
          classesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: LoadingView(),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(12),
              child: InlineFailure(
                  message: AppErrorHandler.message(
                      e, 'We couldn’t load the class list. Try refreshing.'),
                  onRetry: () => ref.invalidate(adminClassesProvider(dept.id))),
            ),
            data: (classes) {
              if (classes.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'No class sections yet. Tap + to add.',
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                );
              }

              // Group by year
              final byYear = <int, List<ClassModel>>{};
              for (final c in classes) {
                byYear.putIfAbsent(c.year, () => []).add(c);
              }

              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: byYear.entries.map((entry) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Year ${entry.key}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: entry.value
                              .map((c) => _ClassChip(
                                    classModel: c,
                                    deptId: dept.id,
                                    onDeleted: () => ref.invalidate(
                                        adminClassesProvider(dept.id)),
                                  ))
                              .toList(),
                        ),
                        const SizedBox(height: 10),
                      ],
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showAddClassDialog(BuildContext context, WidgetRef ref, String deptId) {
    int selectedYear = 1;
    final sectionCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            title: Text(
              'Add Class Section',
              style: TextStyle(
                color: AppColors.adaptiveTextPrimary(brightness),
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Year picker
                  DropdownButtonFormField<int>(
                    initialValue: selectedYear,
                    decoration: InputDecoration(
                      labelText: 'Year',
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                    items: List.generate(5, (i) => i + 1)
                        .map((y) => DropdownMenuItem(
                              value: y,
                              child: Text('Year $y'),
                            ))
                        .toList(),
                    onChanged: (v) =>
                        setDialogState(() => selectedYear = v ?? 1),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: sectionCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Section *',
                      hintText: 'e.g. A',
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Section is required'
                        : null,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text('Cancel',
                    style: TextStyle(
                        color: AppColors.adaptiveTextSecondary(brightness))),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(dialogCtx).colorScheme.primary,
                  foregroundColor: Theme.of(dialogCtx).colorScheme.onPrimary,
                ),
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final sec = sectionCtrl.text.trim().toUpperCase();
                  final confirmed = await confirmAdminAction(
                    dialogCtx,
                    title: 'Confirm Add Section',
                    message:
                        'Add Year $selectedYear Section $sec under ${dept.code}?',
                    confirmLabel: 'Confirm Add',
                  );
                  if (!confirmed) return;
                  if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                  try {
                    await ref.read(adminRepositoryProvider).createClass(
                          departmentId: deptId,
                          year: selectedYear,
                          section: sec,
                        );
                    ref.invalidate(adminClassesProvider(deptId));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Class section created.'),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(AppErrorHandler.message(e,
                              'We couldn’t create this class. Please try again.',
                              duplicate: 'This class already exists.')),
                          backgroundColor: AppColors.danger,
                        ),
                      );
                    }
                  }
                },
                child: const Text('Create'),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Class chip with delete ────────────────────────────────────────────────────

class _ClassChip extends ConsumerWidget {
  const _ClassChip({
    required this.classModel,
    required this.deptId,
    required this.onDeleted,
  });

  final ClassModel classModel;
  final String deptId;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.adaptiveBorder(brightness)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Sec ${classModel.section}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.adaptiveTextPrimary(brightness),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => _confirmDelete(context, ref),
            child: Icon(Icons.close,
                size: 14, color: AppColors.adaptiveTextSecondary(brightness)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          title: Text('Delete Section?',
              style:
                  TextStyle(color: AppColors.adaptiveTextPrimary(brightness))),
          content: Text(
            'Year ${classModel.year} Section ${classModel.section} will be removed. '
            'Students in this section will lose their class assignment.',
            style: TextStyle(
                fontSize: 13,
                color: AppColors.adaptiveTextSecondary(brightness)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(adminRepositoryProvider).deleteClass(classModel.id);
      onDeleted();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Section deleted.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t remove this class. Refresh the class list.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}
