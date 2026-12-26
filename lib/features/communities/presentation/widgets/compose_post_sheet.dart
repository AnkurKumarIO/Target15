import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/posts/post_as_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/services/media_upload_service.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/mentor/data/mentor_providers.dart';
import '../../data/communities_providers.dart';
import '../../data/communities_repository.dart';
import '../../domain/group_post_model.dart';
import '../../domain/post_schedule_formatter.dart';

class ComposePostSheet extends ConsumerStatefulWidget {
  const ComposePostSheet({
    super.key,
    required this.groupType,
    this.scopeId,
    this.mentorYear,
  });

  final GroupType groupType;
  final String? scopeId;
  final int? mentorYear;

  @override
  ConsumerState<ComposePostSheet> createState() => _ComposePostSheetState();
}

class _ComposePostSheetState extends ConsumerState<ComposePostSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  final _slotTimeCtrl = TextEditingController();
  final _slotActivityCtrl = TextEditingController();
  final List<PendingImageItem> _images = [];
  final List<PendingAttachmentItem> _attachments = [];
  final List<PostLink> _links = [];
  final List<ScheduleSlotItem> _scheduleSlots = [];
  String _category = PostScheduleFormatter.categories.first;
  bool _showScheduleSection = false;
  DateTime? _selectedDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  String? _postingRole;
  bool _submitting = false;

  String? _formattedTimeRange(BuildContext context) {
    if (_startTime == null) return null;
    final loc = MaterialLocalizations.of(context);
    final start = loc.formatTimeOfDay(_startTime!);
    if (_endTime == null) return start;
    return '$start - ${loc.formatTimeOfDay(_endTime!)}';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart
        ? (_startTime ?? const TimeOfDay(hour: 9, minute: 0))
        : (_endTime ?? _startTime ?? const TimeOfDay(hour: 10, minute: 0));
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  void _addScheduleSlot() {
    final t = _slotTimeCtrl.text.trim();
    final a = _slotActivityCtrl.text.trim();
    if (t.isEmpty || a.isEmpty) return;
    setState(() {
      _scheduleSlots.add(ScheduleSlotItem(time: t, activity: a));
      _slotTimeCtrl.clear();
      _slotActivityCtrl.clear();
    });
  }

  String _groupLabel() {
    switch (widget.groupType) {
      case GroupType.club:
        return 'Club Post';
      case GroupType.classGroup:
        return 'Class Announcement';
      case GroupType.department:
        return 'Department News';
      case GroupType.tnp:
        return 'TNP Notice';
      case GroupType.sports:
        return 'Sports Notice';
      case GroupType.intramural:
        return 'Intramural Notice';
      case GroupType.mentor:
        return 'Mentor Update';
      case GroupType.mentorYear:
        return 'Year ${widget.mentorYear} · Common Feed';
    }
  }

  Future<void> _pickImages() async {
    try {
      final picked = await ref.read(mediaUploadServiceProvider).pickImages(
            allowMultiple: true,
          );
      if (picked.isEmpty || !mounted) return;
      setState(() {
        for (final file in picked) {
          _images.add(PendingImageItem(pickedFile: file));
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(
                  e, 'We couldn’t select these images. Please try again.'))),
        );
      }
    }
  }

  Future<void> _pickAttachments() async {
    try {
      final picked = await ref.read(mediaUploadServiceProvider).pickFiles(
            allowMultiple: true,
          );
      if (picked.isEmpty || !mounted) return;
      setState(() {
        for (final file in picked) {
          _attachments.add(PendingAttachmentItem(pickedFile: file));
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(
                  e, 'We couldn’t attach the file. Choose another file.'))),
        );
      }
    }
  }

  Future<void> _pickVideo() async {
    try {
      final picked = await ref.read(mediaUploadServiceProvider).pickVideo();
      if (picked == null || !mounted) return;
      setState(() {
        _attachments.add(PendingAttachmentItem(pickedFile: picked));
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(
                  e, 'We couldn’t attach the video. Choose another video.'))),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    final timeLabel = _formattedTimeRange(context);
    setState(() => _submitting = true);
    var closed = false;

    try {
      final uploadService = ref.read(mediaUploadServiceProvider);
      final folder = 'group_${widget.groupType.apiValue}';

      final imageUrls = <String>[];
      for (final item in _images) {
        if (item.existingUrl != null) {
          imageUrls.add(item.existingUrl!);
        } else if (item.pickedFile != null) {
          final url = await uploadService.uploadImage(
            item.pickedFile!,
            bucket: 'attachments',
            folder: folder,
          );
          imageUrls.add(url);
        }
      }

      final attachments = <PostAttachment>[];
      for (final item in _attachments) {
        if (item.existingAttachment != null) {
          attachments.add(item.existingAttachment!);
        } else if (item.pickedFile != null) {
          final uploaded = await uploadService.uploadAttachment(
            item.pickedFile!,
            bucket: 'attachments',
            folder: folder,
          );
          attachments.add(uploaded);
        }
      }

      final isDev = ref.read(devModeProvider);
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id ?? 'dev-user-001';
      final composedBody = PostScheduleFormatter.composeBody(
        bodyText: _bodyCtrl.text,
        category: _category,
        dateLabel: _selectedDate != null
            ? PostScheduleFormatter.formatDate(_selectedDate!)
            : null,
        timeLabel: timeLabel,
        venueLabel: _venueCtrl.text,
        slots: _scheduleSlots,
      );

      final post = GroupPostModel(
        id: isDev ? 'dev-gp-${DateTime.now().microsecondsSinceEpoch}' : '',
        authorId: userId,
        groupType: widget.groupType,
        mentorYear: widget.mentorYear,
        clubId: widget.groupType == GroupType.club ? widget.scopeId : null,
        classId:
            widget.groupType == GroupType.classGroup ? widget.scopeId : null,
        departmentId: switch (widget.groupType) {
          GroupType.department ||
          GroupType.tnp ||
          GroupType.sports =>
            widget.scopeId,
          _ => null,
        },
        title: _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim(),
        body: composedBody,
        imageUrls: imageUrls,
        attachments: attachments,
        links: List<PostLink>.from(_links),
        isApproved: true, // club heads are trusted — posts go live immediately
        createdAt: DateTime.now(),
        authorName: isDev ? 'VNIT Test Student' : null,
        authorRole: _postingRole,
      );

      if (isDev) {
        ref
            .read(devGroupPostsProvider.notifier)
            .update((prev) => [post, ...prev]);
      } else {
        await ref.read(communitiesRepositoryProvider).createPost(post);
      }

      switch (widget.groupType) {
        case GroupType.classGroup:
          ref.invalidate(classPostsProvider(widget.scopeId));
          break;
        case GroupType.department:
          ref.invalidate(departmentPostsProvider(widget.scopeId));
          break;
        case GroupType.tnp:
          ref.invalidate(tnpPostsProvider(widget.scopeId));
          break;
        case GroupType.sports:
          ref.invalidate(sportsPostsProvider(widget.scopeId));
          break;
        case GroupType.intramural:
          ref.invalidate(intramuralPostsProvider);
          break;
        case GroupType.club:
          if (widget.scopeId != null) {
            ref.invalidate(clubPostsProvider(widget.scopeId!));
          }
          break;
        case GroupType.mentorYear:
          ref.invalidate(commonMentorPostsProvider);
          break;
        case GroupType.mentor:
          ref.invalidate(mentorPostsProvider(widget.scopeId));
          ref.invalidate(menteeMentorPostsProvider);
          break;
      }

      if (mounted) {
        closed = true;
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post published!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(e,
                  'We couldn’t confirm your post. Check the feed before posting again.',
                  submission: true))),
        );
      }
    } finally {
      if (mounted && !closed) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _venueCtrl.dispose();
    _slotTimeCtrl.dispose();
    _slotActivityCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.adaptiveBorder(brightness),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              SectionTitle(_groupLabel()),
              if (widget.groupType == GroupType.mentorYear)
                Text('Visible to all Year ${widget.mentorYear} students across departments and their mentors.')
              else if (widget.groupType == GroupType.mentor)
                const Text('Visible to your assigned mentees only.'),
              AppSpacing.gapH12,
              PostAsField(
                target: (
                  channel: widget.groupType.apiValue,
                  scope: widget.scopeId
                ),
                busy: _submitting,
                onSaved: (role) => _postingRole = role,
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: PostScheduleFormatter.categories.map((cat) {
                    final selected = _category == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: _submitting
                            ? null
                            : (_) {
                                setState(() {
                                  _category = cat;
                                  if (cat != 'Announcement') {
                                    _showScheduleSection = true;
                                  }
                                });
                              },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _titleCtrl,
                label: 'Title (optional)',
                hint: 'Give your post a headline...',
                enabled: !_submitting,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _bodyCtrl,
                label: 'Message *',
                hint: 'Write your message or paste links here...',
                maxLines: 5,
                enabled: !_submitting,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Message cannot be empty';
                  }
                  if (v.trim().length > 2000) return 'Maximum 2000 characters';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _ScheduleMetadataSection(
                isExpanded: _showScheduleSection,
                selectedDate: _selectedDate,
                startTime: _startTime,
                endTime: _endTime,
                venueCtrl: _venueCtrl,
                slotTimeCtrl: _slotTimeCtrl,
                slotActivityCtrl: _slotActivityCtrl,
                slots: _scheduleSlots,
                enabled: !_submitting,
                onToggleExpanded: () => setState(
                  () => _showScheduleSection = !_showScheduleSection,
                ),
                onPickDate: _pickDate,
                onClearDate: () => setState(() => _selectedDate = null),
                onPickStartTime: () => _pickTime(isStart: true),
                onClearStartTime: () => setState(() {
                  _startTime = null;
                  _endTime = null;
                }),
                onPickEndTime: () => _pickTime(isStart: false),
                onClearEndTime: () => setState(() => _endTime = null),
                onAddSlot: _addScheduleSlot,
                onRemoveSlot: (i) => setState(() => _scheduleSlots.removeAt(i)),
              ),
              const SizedBox(height: 14),
              MediaAttachmentEditor(
                images: _images,
                onPickImages: _pickImages,
                onRemoveImage: (i) => setState(() => _images.removeAt(i)),
                attachments: _attachments,
                onPickAttachments: _pickAttachments,
                onRemoveAttachment: (i) =>
                    setState(() => _attachments.removeAt(i)),
                onPickVideo: widget.groupType == GroupType.department
                    ? _pickVideo
                    : null,
                links: _links,
                onAddLink: (link) => setState(() => _links.add(link)),
                onRemoveLink: (i) => setState(() => _links.removeAt(i)),
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'Publish',
                isLoading: _submitting,
                onPressed: _submitting ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleMetadataSection extends StatelessWidget {
  const _ScheduleMetadataSection({
    required this.isExpanded,
    required this.selectedDate,
    required this.startTime,
    required this.endTime,
    required this.venueCtrl,
    required this.slotTimeCtrl,
    required this.slotActivityCtrl,
    required this.slots,
    required this.enabled,
    required this.onToggleExpanded,
    required this.onPickDate,
    required this.onClearDate,
    required this.onPickStartTime,
    required this.onClearStartTime,
    required this.onPickEndTime,
    required this.onClearEndTime,
    required this.onAddSlot,
    required this.onRemoveSlot,
  });

  final bool isExpanded;
  final DateTime? selectedDate;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final TextEditingController venueCtrl;
  final TextEditingController slotTimeCtrl;
  final TextEditingController slotActivityCtrl;
  final List<ScheduleSlotItem> slots;
  final bool enabled;
  final VoidCallback onToggleExpanded;
  final VoidCallback onPickDate;
  final VoidCallback onClearDate;
  final VoidCallback onPickStartTime;
  final VoidCallback onClearStartTime;
  final VoidCallback onPickEndTime;
  final VoidCallback onClearEndTime;
  final VoidCallback onAddSlot;
  final ValueChanged<int> onRemoveSlot;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final infoColor = AppColors.adaptiveInfo(brightness);
    final loc = MaterialLocalizations.of(context);
    final hasAny =
        selectedDate != null || startTime != null || slots.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurfaceVariant(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.adaptiveBorder(brightness)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: enabled ? onToggleExpanded : null,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: Padding(
              padding: AppSpacing.paddingSm,
              child: Row(
                children: [
                  Icon(
                    Icons.event_note_rounded,
                    size: 18,
                    color: infoColor,
                  ),
                  AppSpacing.gapW8,
                  Expanded(
                    child: Text(
                      hasAny
                          ? 'Date, Time & Schedule Added'
                          : 'Add Date, Time, Venue & Schedule (optional)',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.adaptiveTextPrimary(brightness),
                      ),
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.adaptiveTextMuted(brightness),
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                0,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 12),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      InputChip(
                        avatar:
                            const Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text(
                          selectedDate != null
                              ? PostScheduleFormatter.formatDate(selectedDate!)
                              : 'Pick Date',
                        ),
                        onPressed: enabled ? onPickDate : null,
                        onDeleted: selectedDate != null && enabled
                            ? onClearDate
                            : null,
                      ),
                      InputChip(
                        avatar: const Icon(Icons.access_time_rounded, size: 15),
                        label: Text(
                          startTime != null
                              ? 'Start: ${loc.formatTimeOfDay(startTime!)}'
                              : 'Start Time',
                        ),
                        onPressed: enabled ? onPickStartTime : null,
                        onDeleted: startTime != null && enabled
                            ? onClearStartTime
                            : null,
                      ),
                      if (startTime != null)
                        InputChip(
                          avatar: const Icon(Icons.timelapse_rounded, size: 15),
                          label: Text(
                            endTime != null
                                ? 'End: ${loc.formatTimeOfDay(endTime!)}'
                                : 'End Time',
                          ),
                          onPressed: enabled ? onPickEndTime : null,
                          onDeleted: endTime != null && enabled
                              ? onClearEndTime
                              : null,
                        ),
                    ],
                  ),
                  AppSpacing.gapH8,
                  AppTextField(
                    controller: venueCtrl,
                    label: 'Venue / Room (optional)',
                    hint: 'e.g. LH-3, CSE Lab 2, or Online',
                    enabled: enabled,
                  ),
                  AppSpacing.gapH12,
                  Text(
                    'Schedule Slots (optional)',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.adaptiveTextSecondary(brightness),
                    ),
                  ),
                  AppSpacing.gapH8,
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: AppTextField(
                          controller: slotTimeCtrl,
                          hint: '10:00 AM',
                          enabled: enabled,
                        ),
                      ),
                      AppSpacing.gapW8,
                      Expanded(
                        flex: 3,
                        child: AppTextField(
                          controller: slotActivityCtrl,
                          hint: 'Session / Subject',
                          enabled: enabled,
                        ),
                      ),
                      AppSpacing.gapW4,
                      IconButton(
                        tooltip: 'Add schedule slot',
                        icon: Icon(Icons.add_circle_rounded, color: infoColor),
                        onPressed: enabled ? onAddSlot : null,
                      ),
                    ],
                  ),
                  if (slots.isNotEmpty) ...[
                    AppSpacing.gapH8,
                    ...List.generate(slots.length, (i) {
                      final slot = slots[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '• ${slot.time} — ${slot.activity}',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.adaptiveTextPrimary(
                                    brightness,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: AppColors.adaptiveTextMuted(brightness),
                              ),
                              onPressed: enabled ? () => onRemoveSlot(i) : null,
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
