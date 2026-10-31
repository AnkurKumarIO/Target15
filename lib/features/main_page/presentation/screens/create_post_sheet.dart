import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_repository.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';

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
  String? _selectedClubId;
  DateTime? _startsAt;
  DateTime? _endsAt;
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
    _selectedClubId = p?.clubId;
    _startsAt = p?.startsAt ?? (widget.existingPost == null ? DateTime.now().add(const Duration(days: 1)) : null);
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
    final current = isStart ? (_startsAt ?? DateTime.now()) : (_endsAt ?? DateTime.now().add(const Duration(hours: 2)));
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 7)),
      lastDate: DateTime.now().add(const Duration(days: 180)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.white,
              onPrimary: AppColors.background,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.white,
              onPrimary: AppColors.background,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (time == null || !mounted) return;

    final result = DateTime(date.year, date.month, date.day, time.hour, time.minute);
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
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final minute = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]}, $hour:$minute $period';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      final repo = ref.read(campusFeedRepositoryProvider);
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id ?? 'dev-user-001';
      final isCouncil = ref.read(isCouncilMemberProvider);

      if (widget.existingPost != null) {
        // Edit existing post
        final updated = widget.existingPost!.copyWith(
          title: _titleCtrl.text.trim(),
          body: _bodyCtrl.text.trim(),
          kind: _kind,
          clubId: _selectedClubId,
          venue: _venueCtrl.text.trim().isEmpty ? null : _venueCtrl.text.trim(),
          startsAt: _startsAt,
          endsAt: _endsAt,
          posterUrl: _posterUrlCtrl.text.trim().isEmpty ? null : _posterUrlCtrl.text.trim(),
        );

        await repo.updatePost(updated);
        ref.invalidate(postDetailProvider(updated.id));
        ref.invalidate(postChangesProvider(updated.id));
      } else {
        // Create new post
        final initialStatus = isCouncil ? PostStatus.approved : PostStatus.pending;
        final newPost = CampusPostModel(
          id: '',
          authorId: userId,
          clubId: _selectedClubId,
          kind: _kind,
          title: _titleCtrl.text.trim(),
          body: _bodyCtrl.text.trim(),
          venue: _venueCtrl.text.trim().isEmpty ? null : _venueCtrl.text.trim(),
          startsAt: _startsAt,
          endsAt: _endsAt,
          posterUrl: _posterUrlCtrl.text.trim().isEmpty ? null : _posterUrlCtrl.text.trim(),
          status: initialStatus,
          approvedBy: isCouncil ? userId : null,
          createdAt: DateTime.now(),
        );

        await repo.createPost(newPost);
      }

      ref.invalidate(campusFeedProvider);
      ref.invalidate(myPostsProvider);
      ref.invalidate(pendingApprovalsProvider);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.existingPost != null
                  ? 'Post updated successfully'
                  : (isCouncil
                      ? 'Post published directly (Council approved)!'
                      : 'Post submitted! Awaiting Council approval.'),
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save post: $e'), backgroundColor: AppColors.danger),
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

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              Text(
                isEditing ? 'Edit Post' : 'Create Campus Post',
                style: AppTextStyles.titleMedium.copyWith(color: AppColors.textPrimary),
              ),
              const SizedBox(height: 16),

              // Kind Selector
              const Text('Post Type', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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
                            color: isSelected ? AppColors.white : AppColors.card,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: isSelected ? AppColors.white : AppColors.border),
                          ),
                          child: Center(
                            child: Text(
                              k.displayName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isSelected ? AppColors.background : AppColors.textSecondary,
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
                      const Text('Posting On Behalf Of (Optional)',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            value: _selectedClubId,
                            isExpanded: true,
                            dropdownColor: AppColors.surface,
                            hint: const Text('Individual / General Notice',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('General Notice (No Club)',
                                    style: TextStyle(color: AppColors.textPrimary, fontSize: 13)),
                              ),
                              ...clubs.map(
                                (c) => DropdownMenuItem<String?>(
                                  value: c.id,
                                  child: Text(c.name,
                                      style: const TextStyle(color: AppColors.textPrimary, fontSize: 13)),
                                ),
                              ),
                            ],
                            onChanged: (val) => setState(() => _selectedClubId = val),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),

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
                  if (v == null || v.trim().isEmpty) return 'Description is required';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Venue
              AppTextField(
                controller: _venueCtrl,
                label: _kind == PostKind.event ? 'Venue *' : 'Location / Venue (Optional)',
                hint: 'e.g. LT-1 or CS Department Lab 201',
                validator: (v) {
                  if (_kind == PostKind.event && (v == null || v.trim().isEmpty)) {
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
                          const Text('Starts At *', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => _pickDateTime(isStart: true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppColors.card,
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.access_time, size: 14, color: AppColors.textSecondary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _formatDateTime(_startsAt),
                                      style: const TextStyle(fontSize: 11, color: AppColors.textPrimary),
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
                          const Text('Ends At (Optional)', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => _pickDateTime(isStart: false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: AppColors.card,
                                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.access_time, size: 14, color: AppColors.textSecondary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _formatDateTime(_endsAt),
                                      style: const TextStyle(fontSize: 11, color: AppColors.textPrimary),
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

              // Poster URL
              AppTextField(
                controller: _posterUrlCtrl,
                label: 'Poster Image URL (Optional)',
                hint: 'https://example.com/poster.jpg',
              ),
              const SizedBox(height: 24),

              // Submit Button
              AppButton(
                label: isEditing ? 'Save Changes' : 'Submit Post',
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
