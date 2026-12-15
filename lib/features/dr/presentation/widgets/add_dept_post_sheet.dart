import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/features/cr/data/cr_repository.dart';
import 'package:college_buddy/features/profile/domain/class_model.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import '../../data/dr_providers.dart';
import '../../data/dr_repository.dart';

/// Supported post options in the DR "Add Post" flow.
enum DrPostOption {
  cr(label: 'CR', postSlug: 'cr', requiresYear: true),
  acr(label: 'ACR', postSlug: 'acr', requiresYear: true),
  adr(label: 'ADR', postSlug: 'adr', requiresYear: false),
  tnpSecretary(
    label: 'TnP Secretary',
    postSlug: 'tnp_rep',
    requiresYear: false,
  ),
  sportsSecretary(
    label: 'Sports Secretary',
    postSlug: 'sports_secretary',
    requiresYear: false,
  ),
  technicalSecretary(
    label: 'Technical Secretary',
    postSlug: 'technical_secretary',
    requiresYear: false,
  ),
  others(label: 'Others', postSlug: null, requiresYear: false);

  const DrPostOption({
    required this.label,
    required this.postSlug,
    required this.requiresYear,
  });

  final String label;
  final String? postSlug;
  final bool requiresYear;
}

/// Opens the modal bottom sheet for appointing a Department Council member.
Future<void> showAddDeptPostSheet({
  required BuildContext context,
  required DrScopeInfo scope,
  required DrRosterData roster,
  DrPostOption? initialPost,
  int? initialYear,
  bool? initialCanPostDeptNotices,
  DrMemberAssignment? replaceAssignment,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AddDeptPostSheet(
      scope: scope,
      roster: roster,
      initialPost: initialPost,
      initialYear: initialYear,
      initialCanPostDeptNotices: initialCanPostDeptNotices,
      replaceAssignment: replaceAssignment,
    ),
  );
}

class AddDeptPostSheet extends ConsumerStatefulWidget {
  const AddDeptPostSheet({
    super.key,
    required this.scope,
    required this.roster,
    this.initialPost,
    this.initialYear,
    this.initialCanPostDeptNotices,
    this.replaceAssignment,
  });

  final DrScopeInfo scope;
  final DrRosterData roster;
  final DrPostOption? initialPost;
  final int? initialYear;
  final bool? initialCanPostDeptNotices;
  final DrMemberAssignment? replaceAssignment;

  @override
  ConsumerState<AddDeptPostSheet> createState() => _AddDeptPostSheetState();
}

class _AddDeptPostSheetState extends ConsumerState<AddDeptPostSheet> {
  final _formKey = GlobalKey<FormState>();
  final _customPostCtrl = TextEditingController();

  DrPostOption? _selectedPost;
  int? _selectedYear;
  ClassModel? _selectedSection;
  CrStudentEntry? _selectedCandidate;
  bool _canPostDeptNotices = false;
  bool _deptNoticeTouched = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedPost = widget.initialPost;
    _selectedYear = widget.initialYear;
    if (widget.initialCanPostDeptNotices != null) {
      _canPostDeptNotices = widget.initialCanPostDeptNotices!;
      _deptNoticeTouched = true;
    } else if (widget.replaceAssignment != null) {
      _canPostDeptNotices = widget.replaceAssignment!.canPostDeptNotices;
      _deptNoticeTouched = true;
    } else if (_selectedPost == DrPostOption.adr) {
      _canPostDeptNotices = true;
    }
    if (_selectedYear != null && widget.replaceAssignment?.classId != null) {
      _selectedSection = widget.roster
          .classesForYear(_selectedYear!)
          .where((c) => c.id == widget.replaceAssignment!.classId)
          .firstOrNull;
    }
  }

  @override
  void dispose() {
    _customPostCtrl.dispose();
    super.dispose();
  }

  String _yearLabel(int year) {
    switch (year) {
      case 1:
        return '1st Year';
      case 2:
        return '2nd Year';
      case 3:
        return '3rd Year';
      case 4:
        return '4th Year';
      default:
        return 'Year $year';
    }
  }

  String? _matchedExistingCustomPostLabel(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;
    final key = canonicalDeptPostKey(trimmed);
    for (final m in widget.roster.members) {
      if (canonicalDeptPostKey(m.post) == key) {
        return formatDeptPostLabel(m.post);
      }
    }
    return null;
  }

  void _syncDefaultDeptNoticeFlag(Map<String, bool> defaults) {
    if (_deptNoticeTouched) return;
    final post = _selectedPost;
    if (post == null) return;
    if (post == DrPostOption.adr) {
      _canPostDeptNotices = true;
      return;
    }
    if (post == DrPostOption.cr || post == DrPostOption.acr) {
      final y = _selectedYear;
      if (y == null) {
        _canPostDeptNotices = false;
        return;
      }
      final yearMembers = [
        ...widget.roster.crsForYear(y),
        ...widget.roster.acrsForYear(y),
      ];
      _canPostDeptNotices = yearMembers.isNotEmpty
          ? yearMembers.any((m) => m.canPostDeptNotices)
          : (defaults['cr_year_$y'] ?? false);
      return;
    }
    final key = post == DrPostOption.others
        ? canonicalDeptPostKey(_customPostCtrl.text)
        : (post.postSlug ?? '');
    if (key.isEmpty) {
      _canPostDeptNotices = false;
      return;
    }
    final existing = widget.roster.membersForPost(key);
    _canPostDeptNotices = existing.isNotEmpty
        ? existing.any((m) => m.canPostDeptNotices)
        : (defaults['post_$key'] ?? false);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final postOption = _selectedPost;
    final candidate = _selectedCandidate;
    if (postOption == null || candidate == null) return;

    final existingPostKeys = widget.roster.members.map((m) => m.post);
    final finalPostKey = postOption == DrPostOption.others
        ? resolveCustomDeptPostKey(
            _customPostCtrl.text,
            existingPosts: existingPostKeys,
          )
        : postOption.postSlug!;

    if (finalPostKey.isEmpty) return;

    final duplicate = widget.roster.membersForPost(finalPostKey).any(
          (m) =>
              m.userId == candidate.id &&
              m.id != widget.replaceAssignment?.id,
        );
    if (duplicate) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${candidate.fullName} already holds ${formatDeptPostLabel(finalPostKey)}.',
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    // Use the explicitly picked section when set; for CR/ACR, fall back to
    // the student's matching class in that year so class posting permissions work.
    ClassModel? assignedClass = _selectedSection;
    if (assignedClass == null &&
        (finalPostKey == 'cr' || finalPostKey == 'acr') &&
        _selectedYear != null &&
        candidate.classId != null) {
      assignedClass = widget.roster
          .classesForYear(_selectedYear!)
          .where((c) => c.id == candidate.classId)
          .firstOrNull;
    }

    setState(() => _saving = true);
    try {
      final profile = ProfileModel(
        id: candidate.id,
        email: candidate.email,
        fullName: candidate.fullName,
        rollNo: candidate.rollNo,
        departmentId: widget.scope.departmentId,
        year: candidate.year ?? _selectedYear,
        classId: assignedClass?.id ?? candidate.classId,
      );

      await ref.read(drActionsProvider).appointMember(
            departmentId: widget.scope.departmentId,
            profile: profile,
            post: finalPostKey,
            assignedClass: assignedClass,
            targetYear: _selectedYear ?? candidate.year,
            canPostDeptNotices:
                postOption == DrPostOption.adr ? true : _canPostDeptNotices,
            replaceAssignmentId: widget.replaceAssignment?.id,
          );

      if (mounted) {
        final label = formatDeptPostLabel(finalPostKey);
        final secSuffix =
            assignedClass != null ? ' (Sec ${assignedClass.section})' : '';
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${candidate.fullName} appointed as $label$secSuffix',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t save this position. Please try again.',
                duplicate: 'This appointment already exists.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final statsAsync = ref.watch(drDeptStudentsStatsProvider);
    final defaults = ref.watch(drDeptNoticeDefaultsProvider);

    final requiresYear = _selectedPost?.requiresYear ?? false;
    final isOthers = _selectedPost == DrPostOption.others;
    final yearClasses = _selectedYear != null
        ? widget.roster.classesForYear(_selectedYear!)
        : const <ClassModel>[];

    final matchedCustomLabel = isOthers
        ? _matchedExistingCustomPostLabel(_customPostCtrl.text)
        : null;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius:
                        BorderRadius.circular(AppSpacing.radiusFull),
                  ),
                ),
              ),
              AppSpacing.gapH12,
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.replaceAssignment != null
                          ? 'Update Position'
                          : 'Add Post',
                      style: AppTextStyles.titleLarge.copyWith(
                        color: textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Close',
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                'Appoint a student from ${widget.scope.departmentCode} to the Department Council.',
                style: AppTextStyles.bodySmall.copyWith(color: textSecondary),
              ),
              AppSpacing.gapH16,

              // 1. Post selector
              DropdownButtonFormField<DrPostOption>(
                initialValue: _selectedPost,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Post *',
                  hintText: 'Select a post',
                ),
                items: DrPostOption.values
                    .map(
                      (option) => DropdownMenuItem<DrPostOption>(
                        value: option,
                        child: Text(option.label),
                      ),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (value) {
                        setState(() {
                          _selectedPost = value;
                          if (value != null &&
                              value.requiresYear &&
                              _selectedYear == null) {
                            _selectedCandidate = null;
                            _selectedSection = null;
                          }
                          _syncDefaultDeptNoticeFlag(defaults);
                        });
                      },
                validator: (value) =>
                    value == null ? 'Please select a post' : null,
              ),

              // 2. Custom post name input (only when Others is selected)
              if (isOthers) ...[
                AppSpacing.gapH12,
                TextFormField(
                  controller: _customPostCtrl,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 100,
                  decoration: InputDecoration(
                    labelText: 'Post Name *',
                    hintText: 'e.g. Cultural Secretary',
                    counterText: '',
                    helperText: matchedCustomLabel != null
                        ? 'Maps to existing post: $matchedCustomLabel'
                        : 'Creates a new post in Department Council',
                  ),
                  onChanged: (_) => setState(() {
                    _syncDefaultDeptNoticeFlag(defaults);
                  }),
                  validator: (value) {
                    if (!isOthers) return null;
                    final trimmed = (value ?? '').trim();
                    if (trimmed.isEmpty) {
                      return 'Please enter the post name';
                    }
                    if (trimmed.length > 100) {
                      return 'Post name must be 100 characters or fewer';
                    }
                    return null;
                  },
                ),
              ],

              // 3. Year (mandatory for CR/ACR, optional for everything else)
              if (_selectedPost != null) ...[
                AppSpacing.gapH12,
                DropdownButtonFormField<int?>(
                  initialValue: _selectedYear,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: requiresYear ? 'Year *' : 'Year (Optional)',
                    hintText: requiresYear
                        ? 'Select academic year'
                        : 'All years (Optional)',
                  ),
                  items: [
                    if (!requiresYear)
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('All years (Optional)'),
                      ),
                    for (final y in DrRosterData.years)
                      DropdownMenuItem<int?>(
                        value: y,
                        child: Text(_yearLabel(y)),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          setState(() {
                            _selectedYear = value;
                            _selectedSection = null;
                            if (value != null &&
                                _selectedCandidate?.year != value) {
                              _selectedCandidate = null;
                            }
                            _syncDefaultDeptNoticeFlag(defaults);
                          });
                        },
                  validator: (value) {
                    if (requiresYear && value == null) {
                      return 'Year is required for ${_selectedPost!.label}';
                    }
                    return null;
                  },
                ),

                // 4. Section (always optional)
                AppSpacing.gapH12,
                DropdownButtonFormField<ClassModel?>(
                  key: ValueKey('section_${_selectedYear ?? 'all'}'),
                  initialValue: yearClasses.contains(_selectedSection)
                      ? _selectedSection
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Section (Optional)',
                  ),
                  items: [
                    DropdownMenuItem<ClassModel?>(
                      value: null,
                      child: Text(
                        _selectedYear == null || yearClasses.isEmpty
                            ? 'None (Optional)'
                            : 'No specific section (Optional)',
                      ),
                    ),
                    ...yearClasses.map(
                      (cls) => DropdownMenuItem<ClassModel?>(
                        value: cls,
                        child: Text('Section ${cls.section}'),
                      ),
                    ),
                  ],
                  onChanged: _saving || yearClasses.isEmpty
                      ? null
                      : (value) => setState(() => _selectedSection = value),
                ),

                // 5. Candidate selector
                AppSpacing.gapH12,
                statsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        AppSpacing.gapW12,
                        Text('Loading department students...'),
                      ],
                    ),
                  ),
                  error: (e, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppErrorHandler.message(e,
                                'We couldn’t load students. Please try again.'),
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.adaptiveDanger(brightness),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () =>
                              ref.invalidate(drDeptStudentsStatsProvider),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                  data: (stats) {
                    if (requiresYear && _selectedYear == null) {
                      return InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Candidate *',
                          enabled: false,
                          helperText:
                              'Select a year above to see that year\'s students.',
                        ),
                        child: Text(
                          'Select a year first',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: textSecondary,
                          ),
                        ),
                      );
                    }

                    final candidates = _selectedYear != null
                        ? stats.studentsForYear(_selectedYear!)
                        : stats.allStudents;

                    final matchedCandidate = candidates
                        .where((c) => c.id == _selectedCandidate?.id)
                        .firstOrNull;

                    String formatCandidate(CrStudentEntry s) {
                      final roll = (s.rollNo != null && s.rollNo!.isNotEmpty)
                          ? '${s.rollNo} · '
                          : '';
                      final yearTag =
                          _selectedYear == null && s.year != null
                              ? ' (Y${s.year})'
                              : '';
                      return '$roll${s.fullName}$yearTag';
                    }

                    return DropdownButtonFormField<CrStudentEntry>(
                      key: ValueKey(
                        'candidate_${_selectedPost?.name}_${_selectedYear ?? 'all'}',
                      ),
                      initialValue: matchedCandidate,
                      isExpanded: true,
                      menuMaxHeight: 320,
                      decoration: InputDecoration(
                        labelText: 'Candidate *',
                        hintText: candidates.isEmpty
                            ? 'No students found'
                            : 'Select student',
                        helperText: _selectedYear != null
                            ? 'Showing ${candidates.length} ${_yearLabel(_selectedYear!)} student(s) in ${widget.scope.departmentCode}'
                            : 'Showing ${candidates.length} student(s) in ${widget.scope.departmentCode}',
                      ),
                      items: candidates
                          .map(
                            (student) => DropdownMenuItem<CrStudentEntry>(
                              value: student,
                              child: Text(
                                formatCandidate(student),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          )
                          .toList(),
                      selectedItemBuilder: (_) => candidates
                          .map(
                            (student) => Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                formatCandidate(student),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _saving || candidates.isEmpty
                          ? null
                          : (value) =>
                              setState(() => _selectedCandidate = value),
                      validator: (value) {
                        if (requiresYear && _selectedYear == null) {
                          return 'Select a year first';
                        }
                        if (value == null) {
                          return 'Please select a candidate';
                        }
                        return null;
                      },
                    );
                  },
                ),
                AppSpacing.gapH8,
                if (_selectedPost == DrPostOption.adr)
                  Container(
                    padding: AppSpacing.paddingSm,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.08),
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        AppSpacing.gapW8,
                        Expanded(
                          child: Text(
                            'ADR automatically has Department Notices & council management rights.',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _canPostDeptNotices,
                    onChanged: _saving
                        ? null
                        : (val) => setState(() {
                              _canPostDeptNotices = val ?? false;
                              _deptNoticeTouched = true;
                            }),
                    title: Text(
                      'Can post under Department Notices',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'Allows posting notices visible to the entire ${widget.scope.departmentCode} department.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: textSecondary,
                      ),
                    ),
                  ),
              ],

              AppSpacing.gapH20,
              AppButton(
                label: 'Save Position',
                isLoading: _saving,
                icon: const Icon(Icons.check_rounded, size: 18),
                onPressed: _selectedPost == null ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
