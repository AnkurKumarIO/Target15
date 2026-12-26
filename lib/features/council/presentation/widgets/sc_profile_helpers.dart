import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/services/media_upload_service.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/domain/profile_model.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/council_providers.dart';
import '../../data/council_repository.dart';
import 'user_search_delegate.dart';

/// Tracks whether the one-time login photo prompt dialog has already been shown
/// for the current signed-in user session.
final scPhotoPromptShownProvider = StateProvider<bool>((ref) {
  ref.watch(currentUserProvider);
  return false;
});

/// Circular Student Council member avatar supporting both Supabase Storage URLs
/// and dev-mode base64 data URIs, with graceful fallback to initials.
class ScAvatar extends StatelessWidget {
  const ScAvatar({
    super.key,
    required this.fullName,
    this.photoUrl,
    this.radius = 20,
    this.showPendingDot = false,
  });

  final String fullName;
  final String? photoUrl;
  final double radius;
  final bool showPendingDot;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final initial = fullName.trim().isNotEmpty
        ? fullName.trim().characters.first.toUpperCase()
        : 'S';
    final trimmedUrl = photoUrl?.trim();
    final hasPhoto = trimmedUrl != null && trimmedUrl.isNotEmpty;
    final diameter = radius * 2;

    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: colorScheme.primary.withValues(alpha: 0.14),
      child: Text(
        initial,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: colorScheme.primary,
          fontSize: radius * 0.72,
        ),
      ),
    );

    final avatar = hasPhoto
        ? ClipOval(
            child: SizedBox(
              width: diameter,
              height: diameter,
              child: SmartPostImage(
                url: trimmedUrl,
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                errorWidget: fallback,
              ),
            ),
          )
        : fallback;

    if (!showPendingDot) return avatar;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        Positioned(
          top: -1,
          right: -1,
          child: Container(
            width: radius * 0.62,
            height: radius * 0.62,
            decoration: BoxDecoration(
              color: AppColors.warning,
              shape: BoxShape.circle,
              border: Border.all(color: colorScheme.surface, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// Exclusive Student Council photo picker + uploader (saves into `sc_avatars`
/// bucket and `user_roles.photo_url` for the currently signed-in SC member).
Future<bool> uploadMyScPhoto(BuildContext context, WidgetRef ref) async {
  try {
    final uploader = ref.read(mediaUploadServiceProvider);
    final picked = await uploader.pickImages(allowMultiple: false);
    if (picked.isEmpty) return false;

    final photoUrl = await uploader.uploadImage(
      picked.first,
      bucket: 'sc_avatars',
      folder: 'avatars',
    );

    final isDev = ref.read(devModeProvider);
    final userId = ref.read(currentUserProvider)?.id;

    if (isDev || userId == null) {
      ref.read(devScPhotoUrlProvider.notifier).state = photoUrl;
    } else {
      await ref.read(councilRepositoryProvider).updateScMemberPhoto(
            userId: userId,
            photoUrl: photoUrl,
          );
      ref.read(scPhotoUrlOverrideProvider.notifier).state = photoUrl;
      ref.invalidate(currentUserRolesProvider);
      ref.invalidate(scMembersProvider);
      ref.invalidate(notificationsControllerProvider);
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Student Council profile picture uploaded.'),
          backgroundColor: AppColors.success,
        ),
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppErrorHandler.message(
              e, 'We couldn’t upload your photo. Please try again.')),
          backgroundColor: AppColors.danger,
        ),
      );
    }
    return false;
  }
}

/// Opens the compulsory Post + Candidate appointment sheet for Student Council.
Future<void> showAddScMemberSheet({
  required BuildContext context,
  required List<ScMemberAssignment> existingMembers,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddScMemberSheet(existingMembers: existingMembers),
  );
}

/// Opens a compulsory Post selection dialog and returns the resolved Post string,
/// or `null` if cancelled. Used both for editing an SC member's post and when
/// Admin grants the `council_member` role.
Future<String?> showScPostPickerDialog({
  required BuildContext context,
  required String title,
  required String subtitle,
  String? initialPost,
  Iterable<String> existingPosts = const [],
  String confirmLabel = 'Save',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ScPostDialog(
      title: title,
      subtitle: subtitle,
      initialPost: initialPost,
      existingPosts: existingPosts,
      confirmLabel: confirmLabel,
    ),
  );
}

class _AddScMemberSheet extends ConsumerStatefulWidget {
  const _AddScMemberSheet({required this.existingMembers});

  final List<ScMemberAssignment> existingMembers;

  @override
  ConsumerState<_AddScMemberSheet> createState() => _AddScMemberSheetState();
}

class _AddScMemberSheetState extends ConsumerState<_AddScMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  final _customPostCtrl = TextEditingController();

  ScPostOption? _selectedPost;
  ProfileModel? _selectedCandidate;
  bool _saving = false;

  @override
  void dispose() {
    _customPostCtrl.dispose();
    super.dispose();
  }

  List<String> get _existingPostLabels => widget.existingMembers
      .map((m) => m.portfolio ?? '')
      .where((p) => p.trim().isNotEmpty)
      .toList();

  Future<void> _pickCandidate(FormFieldState<ProfileModel> fieldState) async {
    final profile = await showSearch<ProfileModel?>(
      context: context,
      delegate: UserSearchDelegate(ref),
    );
    if (profile == null || !mounted) return;

    if (widget.existingMembers.any((m) => m.userId == profile.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${profile.fullName ?? 'This user'} is already a Council member.',
          ),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    setState(() => _selectedCandidate = profile);
    fieldState.didChange(profile);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final postOpt = _selectedPost;
    final candidate = _selectedCandidate;
    if (postOpt == null || candidate == null) return;

    final rawPost =
        postOpt == ScPostOption.others ? _customPostCtrl.text : postOpt.label;
    final finalPost = resolveScPostLabel(
      rawPost,
      existingPosts: _existingPostLabels,
    );
    if (finalPost.isEmpty) return;

    setState(() => _saving = true);
    try {
      await ref.read(councilRepositoryProvider).assignScMember(
            userId: candidate.id,
            post: finalPost,
          );
      ref.invalidate(scMembersProvider);
      ref.invalidate(overviewStatsProvider);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${candidate.fullName ?? 'User'} appointed as $finalPost.',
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
                e, 'We couldn’t confirm the appointment. Refresh the roster.',
                duplicate: 'This appointment already exists.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Council Member',
                          style: AppTextStyles.titleMedium.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Select the compulsory Post and Candidate. They will be notified to upload a profile picture.',
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: textSecondary),
                    onPressed:
                        _saving ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Compulsory Post picker
              DropdownButtonFormField<ScPostOption>(
                initialValue: _selectedPost,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Post *',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
                items: ScPostOption.values
                    .map(
                      (opt) => DropdownMenuItem<ScPostOption>(
                        value: opt,
                        child: Text(opt.label),
                      ),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (val) => setState(() => _selectedPost = val),
                validator: (val) => val == null ? 'Please select a post' : null,
              ),

              if (_selectedPost == ScPostOption.others) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _customPostCtrl,
                  enabled: !_saving,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Post Name *',
                    hintText: 'e.g. Hostel Secretary, Mess Secretary…',
                    prefixIcon: const Icon(Icons.edit_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                  ),
                  validator: (val) {
                    if (_selectedPost != ScPostOption.others) return null;
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter the post name';
                    }
                    return null;
                  },
                ),
              ],

              const SizedBox(height: 14),

              // Compulsory Candidate picker
              FormField<ProfileModel>(
                initialValue: _selectedCandidate,
                validator: (val) =>
                    val == null ? 'Please select a candidate' : null,
                builder: (fieldState) {
                  final candidate = _selectedCandidate;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Candidate *',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap:
                            _saving ? null : () => _pickCandidate(fieldState),
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusSm),
                            border: Border.all(
                              color: fieldState.hasError
                                  ? colorScheme.error
                                  : candidate != null
                                      ? colorScheme.primary
                                      : borderColor,
                            ),
                          ),
                          child: Row(
                            children: [
                              if (candidate != null) ...[
                                ScAvatar(
                                  fullName: candidate.fullName ?? 'Student',
                                  radius: 18,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        candidate.fullName ?? 'Unnamed',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${candidate.rollNo ?? '—'} · ${candidate.email}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: textSecondary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  'Change',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ] else ...[
                                Icon(
                                  Icons.person_search_outlined,
                                  color: textSecondary,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Search & select student candidate…',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: textSecondary,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: textSecondary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (fieldState.hasError) ...[
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.only(left: 12),
                          child: Text(
                            fieldState.errorText!,
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),

              const SizedBox(height: 20),

              AppButton(
                label: 'Appoint Member',
                icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                isLoading: _saving,
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScPostDialog extends StatefulWidget {
  const _ScPostDialog({
    required this.title,
    required this.subtitle,
    this.initialPost,
    this.existingPosts = const [],
    this.confirmLabel = 'Save',
  });

  final String title;
  final String subtitle;
  final String? initialPost;
  final Iterable<String> existingPosts;
  final String confirmLabel;

  @override
  State<_ScPostDialog> createState() => _ScPostDialogState();
}

class _ScPostDialogState extends State<_ScPostDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _customCtrl;
  ScPostOption? _selected;

  @override
  void initState() {
    super.initState();
    _selected = ScPostOption.fromLabel(widget.initialPost);
    _customCtrl = TextEditingController(
      text: _selected == ScPostOption.others ? (widget.initialPost ?? '') : '',
    );
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      title: Text(
        widget.title,
        style: TextStyle(
          color: AppColors.adaptiveTextPrimary(brightness),
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.subtitle,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.adaptiveTextSecondary(brightness),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ScPostOption>(
              initialValue: _selected,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Post *',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
              ),
              items: ScPostOption.values
                  .map(
                    (opt) => DropdownMenuItem<ScPostOption>(
                      value: opt,
                      child: Text(opt.label),
                    ),
                  )
                  .toList(),
              onChanged: (val) => setState(() => _selected = val),
              validator: (val) => val == null ? 'Please select a post' : null,
            ),
            if (_selected == ScPostOption.others) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _customCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Post Name *',
                  hintText: 'e.g. Hostel Secretary…',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  ),
                ),
                validator: (val) {
                  if (_selected != ScPostOption.others) return null;
                  if (val == null || val.trim().isEmpty) {
                    return 'Post name is required';
                  }
                  return null;
                },
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: AppColors.adaptiveTextSecondary(brightness),
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
          ),
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final raw = _selected == ScPostOption.others
                ? _customCtrl.text
                : _selected!.label;
            final resolved = resolveScPostLabel(
              raw,
              existingPosts: widget.existingPosts,
            );
            Navigator.pop(context, resolved);
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
