import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/posts/post_as_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/models/post_attachment.dart';
import 'package:college_buddy/core/services/media_upload_service.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

Future<void> showCampusPostComposer(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CreatePostSheet(),
    );

class CreatePostSheet extends ConsumerStatefulWidget {
  const CreatePostSheet({super.key, this.existingPost});
  final CampusPostModel? existingPost;

  @override
  ConsumerState<CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends ConsumerState<CreatePostSheet> {
  final _formKey = GlobalKey<FormState>();
  late PostKind _kind;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;
  late final TextEditingController _venueCtrl;
  late final TextEditingController _posterUrlCtrl;
  final List<PendingImageItem> _posterImages = [];
  final List<PendingAttachmentItem> _attachments = [];
  final List<PostLink> _links = [];
  String? _selectedClubId;
  late CampusPostAudience _audience;
  Set<String> _audienceTargetIds = {};
  DateTime? _startsAt;
  DateTime? _endsAt;
  String? _postingRole;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final p = widget.existingPost;
    _kind = p?.kind ?? PostKind.event;
    _titleCtrl = TextEditingController(text: p?.title ?? '');
    _bodyCtrl = TextEditingController(text: p?.body ?? '');
    _venueCtrl = TextEditingController(text: p?.venue ?? '');
    _posterUrlCtrl = TextEditingController(text: p?.posterUrl ?? '');
    if (p?.posterUrl != null && p!.posterUrl!.isNotEmpty) {
      _posterImages.add(PendingImageItem(existingUrl: p.posterUrl));
    }
    if (p != null) {
      for (final a in p.attachments) {
        _attachments.add(PendingAttachmentItem(existingAttachment: a));
      }
      _links.addAll(p.links);
    }
    _selectedClubId = p?.clubId;
    _audience = p?.audience ?? CampusPostAudience.everyone;
    _audienceTargetIds = {...(p?.audienceTargetIds ?? const <String>[])};
    _startsAt = p?.startsAt ??
        (widget.existingPost == null
            ? DateTime.now().add(const Duration(days: 1))
            : null);
    _endsAt = p?.endsAt;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _venueCtrl.dispose();
    _posterUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final current = isStart
        ? (_startsAt ?? DateTime.now())
        : (_endsAt ?? DateTime.now().add(const Duration(hours: 2)));
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );

    if (time == null || !mounted) return;

    final result =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      if (isStart) {
        _startsAt = result;
      } else {
        _endsAt = result;
      }
    });
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return 'Select date & time';
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]}, $hour:$minute $period';
  }

  Future<void> _pickPosterImage() async {
    try {
      final picked = await ref.read(mediaUploadServiceProvider).pickImages(
            allowMultiple: false,
          );
      if (picked.isEmpty || !mounted) return;
      setState(() {
        _posterImages
          ..clear()
          ..add(PendingImageItem(pickedFile: picked.first));
        _posterUrlCtrl.clear();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(
                  e, 'We couldn’t select the poster. Choose another image.'))),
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

  bool get _resubmitting =>
      widget.existingPost?.status == PostStatus.rejected &&
      widget.existingPost?.authorId == ref.read(currentUserProvider)?.id;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    final selectedPostingRole = widget.existingPost?.authorRole ?? _postingRole;
    final isCouncilMember =
        ref.read(effectiveUserRolesProvider).asData?.value.isCouncilMember ??
            false;
    if (_audience != CampusPostAudience.everyone &&
        (!isCouncilMember || selectedPostingRole != 'Council Member')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Select Council Member under Post as to target an audience.'),
        ),
      );
      return;
    }
    if (_audience == CampusPostAudience.specificDr &&
        _audienceTargetIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Select at least one DR/ADR to receive this post.')),
      );
      return;
    }
    setState(() => _submitting = true);

    try {
      final uploadService = ref.read(mediaUploadServiceProvider);

      String? posterUrl = _posterUrlCtrl.text.trim().isEmpty
          ? null
          : _posterUrlCtrl.text.trim();
      if (_posterImages.isNotEmpty) {
        final item = _posterImages.first;
        if (item.pickedFile != null) {
          posterUrl = await uploadService.uploadImage(
            item.pickedFile!,
            bucket: 'posters',
            folder: 'campus_posters',
          );
        } else if (item.existingUrl != null) {
          posterUrl = item.existingUrl;
        }
      }

      final attachments = <PostAttachment>[];
      for (final item in _attachments) {
        if (item.existingAttachment != null) {
          attachments.add(item.existingAttachment!);
        } else if (item.pickedFile != null) {
          attachments.add(
            await uploadService.uploadAttachment(
              item.pickedFile!,
              bucket: 'attachments',
              folder: 'campus_posts',
            ),
          );
        }
      }

      final isDev = ref.read(devModeProvider);
      final repo = ref.read(campusFeedRepositoryProvider);
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id ?? 'dev-user-001';
      // Only Council members publish directly.
      final isTrusted = ref.read(isTrustedCampusPosterProvider);

      if (widget.existingPost != null) {
        // Edit existing post
        final updated = widget.existingPost!.copyWith(
          resubmit: _resubmitting,
          title: _titleCtrl.text.trim(),
          body: _bodyCtrl.text.trim(),
          kind: _kind,
          clubId: _selectedClubId,
          audience: _audience,
          audienceTargetIds: _audience == CampusPostAudience.specificDr
              ? _audienceTargetIds.toList()
              : const [],
          venue: _venueCtrl.text.trim().isEmpty ? null : _venueCtrl.text.trim(),
          startsAt: _startsAt,
          endsAt: _endsAt,
          posterUrl: posterUrl,
          attachments: attachments,
          links: List<PostLink>.from(_links),
        );

        if (isDev) {
          ref.read(devCampusPostOverridesProvider.notifier).update((list) => [
                updated,
                ...list.where((p) => p.id != updated.id),
              ]);
        } else {
          await repo.updatePost(updated);
        }
        ref.invalidate(postDetailProvider(updated.id));
        ref.invalidate(postChangesProvider(updated.id));
      } else {
        // Create new post
        final initialStatus =
            isTrusted ? PostStatus.approved : PostStatus.pending;
        final newPost = CampusPostModel(
          id: isDev ? 'dev-post-${DateTime.now().microsecondsSinceEpoch}' : '',
          authorId: userId,
          authorRole: _postingRole,
          authorName: isDev ? 'VNIT Test Student' : null,
          clubId: _selectedClubId,
          audience: _audience,
          audienceTargetIds: _audience == CampusPostAudience.specificDr
              ? _audienceTargetIds.toList()
              : const [],
          kind: _kind,
          title: _titleCtrl.text.trim(),
          body: _bodyCtrl.text.trim(),
          venue: _venueCtrl.text.trim().isEmpty ? null : _venueCtrl.text.trim(),
          startsAt: _startsAt,
          endsAt: _endsAt,
          posterUrl: posterUrl,
          attachments: attachments,
          links: List<PostLink>.from(_links),
          status: initialStatus,
          approvedBy: isTrusted ? userId : null,
          createdAt: DateTime.now(),
        );

        if (isDev) {
          ref
              .read(devCampusPostOverridesProvider.notifier)
              .update((list) => [newPost, ...list]);
        } else {
          await repo.createPost(newPost);
        }
      }

      ref.invalidate(campusFeedProvider);
      ref.invalidate(dashboardFeedProvider);
      ref.invalidate(myPostsProvider);
      ref.invalidate(pendingApprovalsProvider);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.existingPost != null
                  ? (_resubmitting
                      ? 'Resubmitted for review'
                      : 'Post updated successfully')
                  : (isTrusted
                      ? 'Post published directly!'
                      : 'Post submitted! Awaiting Council approval.'),
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(e,
                  'We couldn’t confirm your submission. Check My Posts before trying again.',
                  submission: true)),
              backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clubsAsync = ref.watch(clubsListProvider);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existingPost != null;
    final postingTarget = (channel: 'campus', scope: _selectedClubId);
    final postingRoles =
        ref.watch(postingRolesProvider(postingTarget)).valueOrNull ??
            const <String>[];
    final selectedPostingRole = isEditing
        ? widget.existingPost?.authorRole
        : _postingRole != null && postingRoles.contains(_postingRole)
            ? _postingRole
            : postingRoles.isEmpty
                ? null
                : postingRoles.first;
    final isCouncilMember =
        ref.watch(effectiveUserRolesProvider).asData?.value.isCouncilMember ??
            false;
    final canSelectAudience =
        isCouncilMember && selectedPostingRole == 'Council Member';
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              SectionTitle(isEditing ? 'Edit Post' : 'Create Campus Post'),
              const SizedBox(height: 16),

              // Kind Selector
              Text('Post Type',
                  style: TextStyle(fontSize: 12, color: textSecondary)),
              const SizedBox(height: 8),
              Row(
                children: PostKind.values.map((k) {
                  final isSelected = _kind == k;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GestureDetector(
                        onTap: () => setState(() => _kind = k),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? (theme.brightness == Brightness.dark
                                    ? AppColors.gold
                                    : colorScheme.primary)
                                : surfaceVariant,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isSelected
                                  ? (theme.brightness == Brightness.dark
                                      ? AppColors.gold
                                      : colorScheme.primary)
                                  : borderColor,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              k.displayName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isSelected
                                    ? colorScheme.onPrimary
                                    : textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Club selector (optional)
              clubsAsync.maybeWhen(
                data: (clubs) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Posting On Behalf Of (Optional)',
                          style: TextStyle(fontSize: 12, color: textSecondary)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: surfaceVariant,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          border: Border.all(color: borderColor),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            value: _selectedClubId,
                            isExpanded: true,
                            dropdownColor: colorScheme.surface,
                            hint: Text('Individual / General Notice',
                                style: TextStyle(
                                    color: textSecondary, fontSize: 13)),
                            items: [
                              DropdownMenuItem<String?>(
                                value: null,
                                child: Text('General Notice (No Club)',
                                    style: TextStyle(
                                        color: textPrimary, fontSize: 13)),
                              ),
                              ...clubs.map(
                                (c) => DropdownMenuItem<String?>(
                                  value: c.id,
                                  child: Text(c.name,
                                      style: TextStyle(
                                          color: textPrimary, fontSize: 13)),
                                ),
                              ),
                            ],
                            onChanged: _submitting ||
                                    const {
                                      'Club Head',
                                      'Core Member',
                                      'Club Member'
                                    }.contains(widget.existingPost?.authorRole)
                                ? null
                                : (val) =>
                                    setState(() => _selectedClubId = val),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),

              if (!isEditing)
                PostAsField(
                  target: postingTarget,
                  busy: _submitting,
                  onSaved: (role) => _postingRole = role,
                  onSelectionChanged: (role) => setState(() {
                    _postingRole = role;
                    if (role != 'Council Member') {
                      _audience = CampusPostAudience.everyone;
                      _audienceTargetIds = {};
                    }
                  }),
                ),
              if (canSelectAudience) ...[
                _AudienceField(
                  audience: _audience,
                  onChanged: _submitting
                      ? null
                      : (value) => setState(() {
                            _audience = value;
                            if (value != CampusPostAudience.specificDr) {
                              _audienceTargetIds = {};
                            }
                          }),
                ),
                const SizedBox(height: 16),
              ],
              if (canSelectAudience &&
                  _audience == CampusPostAudience.specificDr) ...[
                _AudienceTargetField(
                  selectedUserIds: _audienceTargetIds,
                  onChanged: _submitting
                      ? null
                      : (userIds) =>
                          setState(() => _audienceTargetIds = userIds),
                ),
                const SizedBox(height: 16),
              ],
              // Title
              AppTextField(
                controller: _titleCtrl,
                label: 'Title *',
                hint: 'e.g. CodeSprint 2027 Annual Hackathon',
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Title is required';
                  if (v.trim().length > 120) return 'Title too long';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Body
              AppTextField(
                controller: _bodyCtrl,
                label: 'Description & Details *',
                hint: 'Describe schedule, rules, guidelines, eligibility...',
                maxLines: 4,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Description is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Venue
              AppTextField(
                controller: _venueCtrl,
                label: _kind == PostKind.event
                    ? 'Venue *'
                    : 'Location / Venue (Optional)',
                hint: 'e.g. LT-1 or CS Department Lab 201',
                validator: (v) {
                  if (_kind == PostKind.event &&
                      (v == null || v.trim().isEmpty)) {
                    return 'Venue is required for events';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Event Start & End Times
              if (_kind == PostKind.event) ...[
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Starts At *',
                              style: TextStyle(
                                  fontSize: 12, color: textSecondary)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => _pickDateTime(isStart: true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: surfaceVariant,
                                borderRadius:
                                    BorderRadius.circular(AppSpacing.radiusMd),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.access_time,
                                      size: 14, color: textSecondary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _formatDateTime(_startsAt),
                                      style: TextStyle(
                                          fontSize: 11, color: textPrimary),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ends At (Optional)',
                              style: TextStyle(
                                  fontSize: 12, color: textSecondary)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => _pickDateTime(isStart: false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: surfaceVariant,
                                borderRadius:
                                    BorderRadius.circular(AppSpacing.radiusMd),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.access_time,
                                      size: 14, color: textSecondary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _formatDateTime(_endsAt),
                                      style: TextStyle(
                                          fontSize: 11, color: textPrimary),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // Poster upload, attachments & links
              Text(
                'Poster, Attachments & Links (Optional)',
                style: TextStyle(fontSize: 12, color: textSecondary),
              ),
              const SizedBox(height: 8),
              MediaAttachmentEditor(
                images: _posterImages,
                allowMultipleImages: false,
                imageButtonLabel: 'Upload Poster',
                onPickImages: _pickPosterImage,
                onRemoveImage: (i) => setState(() => _posterImages.removeAt(i)),
                attachments: _attachments,
                onPickAttachments: _pickAttachments,
                onRemoveAttachment: (i) =>
                    setState(() => _attachments.removeAt(i)),
                links: _links,
                onAddLink: (link) => setState(() => _links.add(link)),
                onRemoveLink: (i) => setState(() => _links.removeAt(i)),
              ),
              if (_posterImages.isEmpty) ...[
                const SizedBox(height: 12),
                AppTextField(
                  controller: _posterUrlCtrl,
                  label: 'Or paste Poster Image URL',
                  hint: 'https://example.com/poster.jpg',
                ),
              ],
              const SizedBox(height: 24),

              // Submit Button
              AppButton(
                label: _resubmitting
                    ? 'Resubmit for review'
                    : isEditing
                        ? 'Save Changes'
                        : 'Submit Post',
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

class _AudienceField extends StatelessWidget {
  const _AudienceField({required this.audience, required this.onChanged});

  final CampusPostAudience audience;
  final ValueChanged<CampusPostAudience>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final ink = AppColors.accentInk(brightness);
    IconData iconFor(CampusPostAudience option) => switch (option) {
          CampusPostAudience.everyone => Icons.groups_outlined,
          CampusPostAudience.departmentCouncil => Icons.badge_outlined,
          CampusPostAudience.specificDr => Icons.person_search_outlined,
          _ => Icons.school_outlined,
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Audience',
          style: theme.textTheme.labelMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 8),
      DropdownButtonFormField<CampusPostAudience>(
        initialValue: audience,
        isExpanded: true,
        isDense: false,
        itemHeight: null,
        borderRadius: BorderRadius.circular(14),
        dropdownColor: theme.colorScheme.surface,
        icon: Icon(Icons.keyboard_arrow_down_rounded, color: ink),
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.only(right: 12),
          prefixIcon: Icon(iconFor(audience), color: ink, size: 21),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: ink, width: 1.5)),
          filled: true,
          fillColor: AppColors.navigationHighlight(brightness),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: ink.withValues(alpha: .25))),
        ),
        style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface, fontWeight: FontWeight.w600),
        selectedItemBuilder: (context) => [
          for (final option in CampusPostAudience.values)
            Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(option.displayName))),
        ],
        items: [
          for (final option in CampusPostAudience.values)
            DropdownMenuItem(
                value: option,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Icon(iconFor(option), size: 20, color: ink),
                    const SizedBox(width: 12),
                    Expanded(child: Text(option.displayName)),
                    if (option == audience)
                      Icon(Icons.check_rounded, size: 20, color: ink),
                  ]),
                ))
        ],
        onChanged: onChanged == null
            ? null
            : (value) {
                if (value != null) onChanged!(value);
              },
      ),
      const SizedBox(height: 6),
      Text('Choose who sees this post in Campus Announcements.',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    ]);
  }
}

class _AudienceTargetField extends ConsumerWidget {
  const _AudienceTargetField({
    required this.selectedUserIds,
    required this.onChanged,
  });

  final Set<String> selectedUserIds;
  final ValueChanged<Set<String>>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final targetsAsync = ref.watch(campusPostAudienceTargetsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Select one or more DR/ADRs',
            style: theme.textTheme.labelMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        targetsAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, stackTrace) => Row(
            children: [
              const Expanded(child: Text('Could not load DR/ADR members.')),
              TextButton(
                onPressed: () =>
                    ref.invalidate(campusPostAudienceTargetsProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
          data: (targets) {
            if (targets.isEmpty) {
              return const Text('No DR/ADR members are currently assigned.');
            }
            return Column(
              children: [
                for (final target in targets)
                  Material(
                    color: Colors.transparent,
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: selectedUserIds.contains(target.userId),
                      title: Text(
                        target.displayName,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onChanged: onChanged == null
                          ? null
                          : (selected) {
                              final updated = {...selectedUserIds};
                              if (selected == true) {
                                updated.add(target.userId);
                              } else {
                                updated.remove(target.userId);
                              }
                              onChanged!(updated);
                            },
                    ),
                  ),
                if (selectedUserIds.isEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Select at least one DR/ADR.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
