import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../domain/class_model.dart';
import '../../domain/department_model.dart';
import '../profile_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.isEditing = false});

  final bool isEditing;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _rollNoController = TextEditingController();

  DepartmentModel? _selectedDepartment;
  int? _selectedYear;
  ClassModel? _selectedClass;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(currentProfileProvider).value;
    if (profile != null) {
      _nameController.text = profile.fullName ?? '';
      _rollNoController.text = profile.rollNo ?? '';
      _selectedDepartment = profile.department;
      _selectedYear = profile.year;
      _selectedClass = profile.classModel;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _rollNoController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDepartment == null ||
        _selectedYear == null ||
        _selectedClass == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please select department, year, and class/section')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final success =
        await ref.read(currentProfileProvider.notifier).updateProfile(
              fullName: _nameController.text.trim(),
              rollNo: _rollNoController.text.trim().toUpperCase(),
              departmentId: _selectedDepartment!.id,
              year: _selectedYear!,
              classId: _selectedClass!.id,
              department: _selectedDepartment,
              classModel: _selectedClass,
            );

    if (mounted) {
      setState(() => _isSubmitting = false);
      if (success) {
        if (widget.isEditing) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Academic info updated')),
          );
          if (context.canPop()) {
            context.pop();
          }
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Failed to save profile. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final departmentsAsync = ref.watch(departmentsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Edit Academic Info' : 'Complete Your Profile',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isEditing
                      ? 'Update Academic Details'
                      : 'Welcome to College Buddy 👋',
                  style: AppTextStyles.displayMedium,
                ),
                AppSpacing.gapH8,
                Text(
                  'Please fill in your academic details to personalize announcements for your class and department.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.7),
                  ),
                ),
                AppSpacing.gapH24,

                // Full Name
                AppTextField(
                  controller: _nameController,
                  label: 'Full Name',
                  hint: 'e.g. Ankur Kumar',
                  prefixIcon: const Icon(Icons.person_outline),
                  textInputAction: TextInputAction.next,
                  validator: (v) => Validators.validateRequired(v, 'Full Name'),
                ),
                AppSpacing.gapH16,

                // Roll Number
                AppTextField(
                  controller: _rollNoController,
                  label: 'VNIT Roll Number',
                  hint: 'e.g. BT22CSE045',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  textInputAction: TextInputAction.next,
                  validator: Validators.validateRollNumber,
                ),
                AppSpacing.gapH16,

                // Department Dropdown
                const Text('Department', style: AppTextStyles.labelMedium),
                AppSpacing.gapH8,
                departmentsAsync.when(
                  data: (departments) {
                    final selectedDept = _selectedDepartment != null &&
                            departments.contains(_selectedDepartment)
                        ? _selectedDepartment
                        : null;
                    return DropdownButtonFormField<DepartmentModel>(
                      key: ValueKey('dept_${selectedDept?.id}'),
                      initialValue: selectedDept,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        hintText: 'Select your department',
                        prefixIcon: Icon(Icons.account_balance_outlined),
                      ),
                      items: departments.map((dept) {
                        return DropdownMenuItem(
                          value: dept,
                          child: Text(
                            '${dept.code} - ${dept.name}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (dept) {
                        setState(() {
                          _selectedDepartment = dept;
                          _selectedClass = null;
                        });
                      },
                      validator: (v) =>
                          v == null ? 'Please select your department' : null,
                    );
                  },
                  loading: () =>
                      const LoadingView(message: 'Loading departments...'),
                  error: (e, _) => Text('Failed to load departments: $e',
                      style: const TextStyle(color: AppColors.error)),
                ),
                AppSpacing.gapH16,

                // Year of Study Dropdown
                const Text('Year of Study', style: AppTextStyles.labelMedium),
                AppSpacing.gapH8,
                DropdownButtonFormField<int>(
                  initialValue: _selectedYear,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    hintText: 'Select your year',
                    prefixIcon: Icon(Icons.school_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('1st Year')),
                    DropdownMenuItem(value: 2, child: Text('2nd Year')),
                    DropdownMenuItem(value: 3, child: Text('3rd Year')),
                    DropdownMenuItem(value: 4, child: Text('4th Year')),
                    DropdownMenuItem(
                        value: 5, child: Text('5th Year (B.Arch)')),
                  ],
                  onChanged: (year) {
                    setState(() {
                      _selectedYear = year;
                      _selectedClass = null;
                    });
                  },
                  validator: (v) =>
                      v == null ? 'Please select your year' : null,
                ),
                AppSpacing.gapH16,

                // Class / Section Dropdown (enabled if department & year selected)
                if (_selectedDepartment != null && _selectedYear != null) ...[
                  const Text('Class / Section',
                      style: AppTextStyles.labelMedium),
                  AppSpacing.gapH8,
                  Consumer(
                    builder: (context, ref, child) {
                      final classesAsync = ref.watch(
                        classesListProvider(
                          ClassesQueryParam(
                            departmentId: _selectedDepartment!.id,
                            year: _selectedYear!,
                          ),
                        ),
                      );

                      return classesAsync.when(
                        data: (classes) {
                          final selectedClass = _selectedClass != null &&
                                  classes.contains(_selectedClass)
                              ? _selectedClass
                              : null;
                          return DropdownButtonFormField<ClassModel>(
                            key: ValueKey(
                              'class_${_selectedDepartment?.id}_$_selectedYear',
                            ),
                            initialValue: selectedClass,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              hintText: 'Select section',
                              prefixIcon: Icon(Icons.groups_outlined),
                            ),
                            items: classes.map((c) {
                              return DropdownMenuItem(
                                value: c,
                                child: Text(
                                  c.displayName,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (c) =>
                                setState(() => _selectedClass = c),
                            validator: (v) =>
                                v == null ? 'Please select your section' : null,
                          );
                        },
                        loading: () =>
                            const LoadingView(message: 'Loading classes...'),
                        error: (e, _) => Text('Error loading classes: $e',
                            style: const TextStyle(color: AppColors.error)),
                      );
                    },
                  ),
                  AppSpacing.gapH24,
                ] else ...[
                  AppSpacing.gapH16,
                ],

                // Submit Button
                AppButton(
                  label:
                      widget.isEditing ? 'Save Changes' : 'Complete Onboarding',
                  isLoading: _isSubmitting,
                  icon: Icon(
                    widget.isEditing
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                  ),
                  onPressed: _submit,
                ),
                AppSpacing.gapH20,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
