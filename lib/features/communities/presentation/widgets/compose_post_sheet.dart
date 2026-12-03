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
import '../../data/communities_providers.dart';
import '../../data/communities_repository.dart';
import '../../domain/group_post_model.dart';

class ComposePostSheet extends ConsumerStatefulWidget {
  const ComposePostSheet({
    super.key,
    required this.groupType,
    this.scopeId,
  });

  final GroupType groupType;
  final String? scopeId;

  @override
  ConsumerState<ComposePostSheet> createState() => _ComposePostSheetState();
}

class _ComposePostSheetState extends ConsumerState<ComposePostSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final List<PendingImageItem> _images = [];
  final List<PendingAttachmentItem> _attachments = [];
  final List<PostLink> _links = [];
  bool _submitting = false;

  String _groupLabel() {
    switch (widget.groupType) {
      case GroupType.club: return 'Club Post';
      case GroupType.classGroup: return 'Class Announcement';
      case GroupType.department: return 'Department News';
      case GroupType.tnp: return 'TNP Notice';
      case GroupType.sports: return 'Sports Notice';
      case GroupType.intramural: return 'Intramural Notice';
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
          SnackBar(content: Text('Could not select images: $e')),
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
          SnackBar(content: Text('Could not attach file: $e')),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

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
            bucket: 'communities',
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

      final post = GroupPostModel(
        id: isDev ? 'dev-gp-${DateTime.now().microsecondsSinceEpoch}' : '',
        authorId: userId,
        groupType: widget.groupType,
        clubId: widget.groupType == GroupType.club ? widget.scopeId : null,
        classId: widget.groupType == GroupType.classGroup ? widget.scopeId : null,
        departmentId: widget.groupType == GroupType.department ? widget.scopeId : null,
        title: _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim(),
        body: _bodyCtrl.text.trim(),
        imageUrls: imageUrls,
        attachments: attachments,
        links: List<PostLink>.from(_links),
        isApproved: widget.groupType != GroupType.club,
        createdAt: DateTime.now(),
        authorName: isDev ? 'VNIT Test Student' : null,
      );

      if (isDev) {
        ref.read(devGroupPostsProvider.notifier).update((prev) => [post, ...prev]);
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
          ref.invalidate(tnpPostsProvider);
          break;
        case GroupType.sports:
          ref.invalidate(sportsPostsProvider);
          break;
        case GroupType.intramural:
          ref.invalidate(intramuralPostsProvider);
          break;
        case GroupType.club:
          if (widget.scopeId != null) {
            ref.invalidate(clubPostsProvider(widget.scopeId!));
          }
          break;
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post published!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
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
              Text(
                _groupLabel(),
                style: AppTextStyles.titleMedium.copyWith(
                  color: AppColors.adaptiveTextPrimary(brightness),
                ),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _titleCtrl,
                label: 'Title (optional)',
                hint: 'Give your post a headline...',
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _bodyCtrl,
                label: 'Message *',
                hint: 'Write your message or paste links here...',
                maxLines: 5,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Message cannot be empty';
                  if (v.trim().length > 2000) return 'Maximum 2000 characters';
                  return null;
                },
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
