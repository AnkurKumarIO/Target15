import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../../roles/presentation/role_provider.dart';
import '../../data/council_providers.dart';
import '../../data/council_repository.dart';
import '../widgets/sc_profile_helpers.dart';

class CouncilMembersTab extends ConsumerStatefulWidget {
  const CouncilMembersTab({super.key});

  @override
  ConsumerState<CouncilMembersTab> createState() => _CouncilMembersTabState();
}

class _CouncilMembersTabState extends ConsumerState<CouncilMembersTab> {
  bool _uploadingPhoto = false;

  Future<void> _handleUploadMyPhoto() async {
    if (_uploadingPhoto) return;
    setState(() => _uploadingPhoto = true);
    try {
      await uploadMyScPhoto(context, ref);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(scMembersProvider);
    final currentUserId = ref.watch(currentUserProvider)?.id;
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    final photoOverride = ref.watch(scPhotoUrlOverrideProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);

    return membersAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
          message:
              AppErrorHandler.message(e, 'We couldn’t load Council members.'),
          onRetry: () => ref.invalidate(scMembersProvider)),
      data: (members) {
        final selfMember = currentUserId == null
            ? null
            : members.where((m) => m.userId == currentUserId).firstOrNull;
        final myPhotoUrl = (photoOverride?.trim().isNotEmpty ?? false)
            ? photoOverride
            : (selfMember?.photoUrl ?? rolesState?.scPhotoUrl);
        final myHasPhoto = myPhotoUrl != null && myPhotoUrl.trim().isNotEmpty;
        final myPost = selfMember?.portfolio ?? rolesState?.scPost;

        return RefreshIndicator(
          color: colorScheme.primary,
          onRefresh: () async => ref.invalidate(scMembersProvider),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CampusHeader(
                          icon: Icons.groups_outlined,
                          title: 'Student Council',
                          subtitle:
                              'Appoint members with their post and profile picture for the campus directory & complaint portal.'),
                      const SizedBox(height: 14),

                      // ── Exclusive SC Self Photo Card ──────────────────────
                      if (rolesState?.isCouncilMember ?? false) ...[
                        _MyScPhotoCard(
                          fullName: selfMember?.fullName ?? 'You',
                          post: myPost,
                          photoUrl: myPhotoUrl,
                          hasPhoto: myHasPhoto,
                          uploading: _uploadingPhoto,
                          borderColor: borderColor,
                          brightness: brightness,
                          onUploadTap: _handleUploadMyPhoto,
                        ),
                        const SizedBox(height: 16),
                      ],

                      // ── Count + Add button row ────────────────────────────
                      Row(
                        children: [
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Council Members  ',
                                    style: AppTextStyles.titleMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.adaptiveTextPrimary(
                                          brightness),
                                    ),
                                  ),
                                  TextSpan(
                                    text: '${members.length}',
                                    style: AppTextStyles.titleMedium.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () => _addMember(context, members),
                            icon:
                                const Icon(Icons.person_add_outlined, size: 16),
                            label: const Text('Add Member'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              textStyle: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),

              // ── Member list ───────────────────────────────────────────────
              if (members.isEmpty)
                const SliverFillRemaining(
                  child: EmptyView(
                    icon: Icons.group_outlined,
                    title: 'No Members Yet',
                    subtitle:
                        'Tap "Add Member" to assign students to the Student Council.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: SliverList.separated(
                    itemCount: members.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final m = members[i];
                      final isSelf =
                          currentUserId != null && m.userId == currentUserId;
                      return _MemberCard(
                        member: m,
                        effectivePhotoUrl: isSelf ? myPhotoUrl : m.photoUrl,
                        isSelf: isSelf,
                        borderColor: borderColor,
                        brightness: brightness,
                        onRemove: () => _removeMember(context, m),
                        onEditPortfolio: () =>
                            _editPortfolio(context, m, members),
                        onUploadPhoto: isSelf ? _handleUploadMyPhoto : null,
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  // ── Add member ─────────────────────────────────────────────────────────────

  Future<void> _addMember(
    BuildContext context,
    List<ScMemberAssignment> existing,
  ) async {
    await showAddScMemberSheet(
      context: context,
      existingMembers: existing,
    );
  }

  // ── Remove member ──────────────────────────────────────────────────────────

  Future<void> _removeMember(
    BuildContext context,
    ScMemberAssignment member,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Text(
            'Remove Council Member?',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            '${member.fullName} (${member.rollNo}) will lose all Student Council permissions immediately.',
            style: TextStyle(
              color: AppColors.adaptiveTextSecondary(brightness),
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(
                'Cancel',
                style: TextStyle(
                    color: AppColors.adaptiveTextSecondary(brightness)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogCtx, true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(councilRepositoryProvider).removeScMember(member.rowId);
      ref.invalidate(scMembersProvider);
      ref.invalidate(overviewStatsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${member.fullName} removed from Council.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppErrorHandler.message(e,
                'We couldn’t confirm the removal. Refresh the Council roster.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  // ── Edit post ──────────────────────────────────────────────────────────────

  Future<void> _editPortfolio(
    BuildContext context,
    ScMemberAssignment member,
    List<ScMemberAssignment> allMembers,
  ) async {
    final existingPosts = allMembers
        .map((m) => m.portfolio ?? '')
        .where((p) => p.trim().isNotEmpty);
    final result = await showScPostPickerDialog(
      context: context,
      title: 'Change Post',
      subtitle: 'Select ${member.fullName}\'s post in the Student Council.',
      initialPost: member.portfolio,
      existingPosts: existingPosts,
      confirmLabel: 'Save',
    );

    if (result == null || !context.mounted) return;

    try {
      await ref
          .read(councilRepositoryProvider)
          .updateScMemberPortfolio(member.rowId, result);
      ref.invalidate(scMembersProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Post updated to "$result".'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t update the designation. Please try again.')),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}

// ── Exclusive SC Self Photo Upload Card ───────────────────────────────────────

class _MyScPhotoCard extends StatelessWidget {
  const _MyScPhotoCard({
    required this.fullName,
    required this.post,
    required this.photoUrl,
    required this.hasPhoto,
    required this.uploading,
    required this.borderColor,
    required this.brightness,
    required this.onUploadTap,
  });

  final String fullName;
  final String? post;
  final String? photoUrl;
  final bool hasPhoto;
  final bool uploading;
  final Color borderColor;
  final Brightness brightness;
  final VoidCallback onUploadTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final accentBorder = hasPhoto
        ? borderColor
        : AppColors.warning.withValues(alpha: 0.6);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hasPhoto
            ? colorScheme.surface
            : AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: accentBorder),
      ),
      child: Row(
        children: [
          ScAvatar(
            fullName: fullName,
            photoUrl: photoUrl,
            radius: 26,
            showPendingDot: !hasPhoto,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasPhoto
                      ? 'Your Council Photo'
                      : 'Upload Your Profile Picture',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  post != null && post!.trim().isNotEmpty
                      ? '$post · ${hasPhoto ? 'Visible to students' : 'Required for SC directory'}'
                      : (hasPhoto
                          ? 'Visible to students in SC directory'
                          : 'Required for the Student Council directory'),
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: uploading ? null : onUploadTap,
            icon: uploading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    hasPhoto
                        ? Icons.photo_camera_outlined
                        : Icons.add_a_photo_outlined,
                    size: 16,
                  ),
            label: Text(hasPhoto ? 'Change' : 'Upload'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Member card ───────────────────────────────────────────────────────────────

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.effectivePhotoUrl,
    required this.isSelf,
    required this.borderColor,
    required this.brightness,
    required this.onRemove,
    required this.onEditPortfolio,
    this.onUploadPhoto,
  });

  final ScMemberAssignment member;
  final String? effectivePhotoUrl;
  final bool isSelf;
  final Color borderColor;
  final Brightness brightness;
  final VoidCallback onRemove;
  final VoidCallback onEditPortfolio;
  final VoidCallback? onUploadPhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final hasPhoto =
        effectivePhotoUrl != null && effectivePhotoUrl!.trim().isNotEmpty;
    final hasPost =
        member.portfolio != null && member.portfolio!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          // Avatar
          ScAvatar(
            fullName: member.fullName,
            photoUrl: effectivePhotoUrl,
            radius: 20,
            showPendingDot: !hasPhoto,
          ),
          const SizedBox(width: 12),

          // Name + roll + email + post
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isSelf ? '${member.fullName} (You)' : member.fullName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // SC badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: colorScheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        'SC',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  member.rollNo,
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
                Text(
                  member.email,
                  style: TextStyle(fontSize: 11, color: textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: (hasPost
                                ? colorScheme.secondary
                                : AppColors.warning)
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: (hasPost
                                  ? colorScheme.secondary
                                  : AppColors.warning)
                              .withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        hasPost ? member.portfolio! : 'Post unassigned',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: hasPost
                              ? colorScheme.secondary
                              : AppColors.warning,
                        ),
                      ),
                    ),
                    if (!hasPhoto)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Text(
                          'Photo pending',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          if (isSelf && onUploadPhoto != null)
            IconButton(
              icon: Icon(
                hasPhoto
                    ? Icons.photo_camera_outlined
                    : Icons.add_a_photo_outlined,
                size: 18,
                color: colorScheme.primary,
              ),
              tooltip: hasPhoto ? 'Change photo' : 'Upload photo',
              visualDensity: VisualDensity.compact,
              onPressed: onUploadPhoto,
            ),

          // Change post button
          IconButton(
            icon: Icon(Icons.edit_outlined,
                size: 16, color: AppColors.adaptiveTextSecondary(brightness)),
            tooltip: 'Change post',
            visualDensity: VisualDensity.compact,
            onPressed: onEditPortfolio,
          ),

          // Remove button
          IconButton(
            icon: const Icon(Icons.person_remove_outlined,
                size: 18, color: AppColors.danger),
            tooltip: 'Remove from Council',
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
