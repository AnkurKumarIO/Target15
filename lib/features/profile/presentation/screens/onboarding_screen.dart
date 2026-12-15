import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/utils/validators.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../domain/class_model.dart';
import '../../domain/department_model.dart';
import '../profile_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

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
    final profile = ref.read(currentProfileProvider).valueOrNull;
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
    if (_selectedDepartment == null || _selectedYear == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select your department and year')),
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
              classId: _selectedClass?.id,
              department: _selectedDepartment,
              classModel: _selectedClass,
            );

    if (mounted) {
      setState(() => _isSubmitting = false);
      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Failed to save profile. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    if (profile.hasError) {
      return Scaffold(
        body: SafeArea(
          child: ErrorView(
            message: AppErrorHandler.message(
              profile.error,
              'We couldn’t load your profile.',
            ),
            onRetry: () =>
                ref.read(currentProfileProvider.notifier).loadProfile(),
          ),
        ),
      );
    }
    final departmentsAsync = ref.watch(departmentsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Your Profile'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CampusHeader(
                    icon: Icons.school_outlined,
                    title: 'Welcome to College Buddy',
                    subtitle:
                        'Your name, roll number, department, year and class cannot be changed once submitted.'),
                AppSpacing.gapH24,

                // Full Name
                AppTextField(
                  controller: _nameController,
                  label: 'Full Name',
                  hint: 'Enter your full name',
                  prefixIcon: const Icon(Icons.person_outline),
                  textInputAction: TextInputAction.next,
                  validator: (v) => Validators.validateRequired(v, 'Full Name'),
                ),
                AppSpacing.gapH16,

                // Roll Number
                AppTextField(
                  controller: _rollNoController,
                  label: 'VNIT Roll Number',
                  hint: 'Enter your roll number',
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
                  error: (e, _) => InlineFailure(
                      message: AppErrorHandler.message(
                          e, 'We couldn’t load departments.'),
                      onRetry: () => ref.invalidate(departmentsListProvider)),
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

                // Class / Section Dropdown (optional, shown when department & year selected)
                if (_selectedDepartment != null && _selectedYear != null) ...[
                  const Text('Class / Section (Optional)',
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
                          return DropdownButtonFormField<ClassModel?>(
                            key: ValueKey(
                              'class_${_selectedDepartment?.id}_$_selectedYear',
                            ),
                            initialValue: selectedClass,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              hintText: 'Select section (optional)',
                              prefixIcon: Icon(Icons.groups_outlined),
                            ),
                            items: [
                              const DropdownMenuItem<ClassModel?>(
                                value: null,
                                child: Text(
                                  'No section (Optional)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ...classes.map((c) {
                                return DropdownMenuItem<ClassModel?>(
                                  value: c,
                                  child: Text(
                                    c.displayName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }),
                            ],
                            onChanged: (c) =>
                                setState(() => _selectedClass = c),
                          );
                        },
                        loading: () =>
                            const LoadingView(message: 'Loading classes...'),
                        error: (e, _) => InlineFailure(
                            message: AppErrorHandler.message(
                                e, 'We couldn’t load classes.'),
                            onRetry: () => ref.invalidate(classesListProvider(
                                ClassesQueryParam(
                                    departmentId: _selectedDepartment!.id,
                                    year: _selectedYear!)))),
                      );
                    },
                  ),
                  AppSpacing.gapH24,
                ] else ...[
                  AppSpacing.gapH16,
                ],

                // Submit Button
                AppButton(
                  label: 'Complete Onboarding',
                  isLoading: _isSubmitting,
                  icon: const Icon(Icons.arrow_forward_rounded),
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
