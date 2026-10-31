import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id ?? 'dev-user-001';

      final post = GroupPostModel(
        id: '',
        authorId: userId,
        groupType: widget.groupType,
        clubId: widget.groupType == GroupType.club ? widget.scopeId : null,
        classId: widget.groupType == GroupType.classGroup ? widget.scopeId : null,
        departmentId: widget.groupType == GroupType.department ? widget.scopeId : null,
        title: _titleCtrl.text.trim().isEmpty ? null : _titleCtrl.text.trim(),
        body: _bodyCtrl.text.trim(),
        isApproved: widget.groupType != GroupType.club,
        createdAt: DateTime.now(),
      );

      await ref.read(communitiesRepositoryProvider).createPost(post);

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
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              _groupLabel(),
              style: AppTextStyles.titleMedium.copyWith(color: AppColors.textPrimary),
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
              hint: 'Write your message here...',
              maxLines: 5,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Message cannot be empty';
                if (v.trim().length > 2000) return 'Maximum 2000 characters';
                return null;
              },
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
    );
  }
}
