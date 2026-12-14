import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/services/file_picker_helper.dart';
import 'package:college_buddy/core/services/media_upload_service.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/app_text_field.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import '../../data/communities_providers.dart';
import '../../data/communities_repository.dart';
import '../../domain/club_model.dart';
import '../../domain/group_post_model.dart';
import '../widgets/group_feed.dart';

void showClubBrandingEditor(BuildContext context, ClubModel club) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _EditClubBrandingSheet(club: club),
  );
}

class ClubDetailScreen extends ConsumerStatefulWidget {
  const ClubDetailScreen({super.key, required this.clubId});
  final String clubId;

  @override
  ConsumerState<ClubDetailScreen> createState() => _ClubDetailScreenState();
}

class _ClubDetailScreenState extends ConsumerState<ClubDetailScreen> {
  bool? _isFollowing;
  bool _followLoading = false;

  Future<void> _toggleFollow(ClubModel club) async {
    setState(() => _followLoading = true);
    try {
      final repo = ref.read(communitiesRepositoryProvider);
      final following = _isFollowing ?? club.isFollowing;
      if (!ref.read(devModeProvider)) {
        if (following) {
          await repo.unfollowClub(club.id);
        } else {
          await repo.followClub(club.id);
        }
      }
      setState(() => _isFollowing = !following);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _followLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final postsAsync = ref.watch(clubPostsProvider(widget.clubId));
    ref.watch(unreadClubIdsProvider);
    scheduleMarkRoutesRead(
      context,
      ref,
      shouldMark: postsAsync.hasValue,
      routes: ['/clubs/${widget.clubId}'],
    );
    final canPostClub = ref.watch(canPostClubProvider(widget.clubId));
    final canManageClub = ref.watch(canManageClubProvider(widget.clubId));
    final isHead = ref.watch(isClubHeadProvider(widget.clubId));
    final followedAsync = ref.watch(clubFollowedIdsProvider);
    final theme = Theme.of(context);
    final textPrimary = AppColors.adaptiveTextPrimary(theme.brightness);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          'Club',
          style: AppTextStyles.titleMedium.copyWith(color: textPrimary),
        ),
        iconTheme: IconThemeData(color: textPrimary),
        actions: [
          if (canManageClub)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () => context.push('/clubs/${widget.clubId}/manage'),
                icon: Icon(
                  isHead
                      ? Icons.manage_accounts_outlined
                      : Icons.group_add_outlined,
                  size: 18,
                ),
                label: const Text(
                  'Manage',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
      body: followedAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (followedIds) {
          final isFollowing = _isFollowing ?? followedIds.contains(widget.clubId);
          return GroupFeed(
            postsAsync: postsAsync,
            canPost: canPostClub,
            groupType: GroupType.club,
            scopeId: widget.clubId,
            emptyTitle: 'No Posts Yet',
            emptySubtitle: 'The club hasn\'t posted anything yet.',
            emptyIcon: Icons.article_outlined,
            headerWidget: _ClubHeader(
              clubId: widget.clubId,
              isFollowing: isFollowing,
              followLoading: _followLoading,
              canEditBranding: canManageClub,
              onToggleFollow: _toggleFollow,
              onEditBranding: (club) => showClubBrandingEditor(context, club),
            ),
          );
        },
      ),
    );
  }
}

class _ClubHeader extends ConsumerWidget {
  const _ClubHeader({
    required this.clubId,
    required this.isFollowing,
    required this.followLoading,
    required this.canEditBranding,
    required this.onToggleFollow,
    required this.onEditBranding,
  });

  final String clubId;
  final bool isFollowing;
  final bool followLoading;
  final bool canEditBranding;
  final void Function(ClubModel) onToggleFollow;
  final void Function(ClubModel) onEditBranding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clubsAsync = ref.watch(clubsListProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final cardColor = AppColors.adaptiveCard(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final textMuted = AppColors.adaptiveTextMuted(brightness);

    return clubsAsync.maybeWhen(
      data: (List<ClubModel> clubs) {
        ClubModel? club;
        try {
          club = clubs.firstWhere((c) => c.id == clubId);
        } catch (_) {}

        if (club == null) return const SizedBox.shrink();
        final resolvedClub = club;

        return Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
            border: Border.all(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cover banner
              Stack(
                children: [
                  GestureDetector(
                    onTap: resolvedClub.coverUrl != null
                        ? () => showImageLightbox(
                              context,
                              [resolvedClub.coverUrl!],
                            )
                        : null,
                    child: SizedBox(
                      height: 140,
                      width: double.infinity,
                      child: resolvedClub.coverUrl != null
                          ? SmartPostImage(
                              url: resolvedClub.coverUrl!,
                              fit: BoxFit.cover,
                              errorWidget: _defaultBanner(context, resolvedClub.name),
                            )
                          : _defaultBanner(context, resolvedClub.name),
                    ),
                  ),
                  if (canEditBranding)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Material(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          onTap: () => onEditBranding(resolvedClub),
                          borderRadius: BorderRadius.circular(20),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 14,
                                  color: AppColors.white,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Edit Media',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: resolvedClub.logoUrl != null
                              ? () => showImageLightbox(
                                    context,
                                    [resolvedClub.logoUrl!],
                                  )
                              : null,
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: surfaceVariant,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderColor),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: resolvedClub.logoUrl != null
                                ? SmartPostImage(
                                    url: resolvedClub.logoUrl!,
                                    fit: BoxFit.cover,
                                    errorWidget: _fallback(resolvedClub.name, textSecondary),
                                  )
                                : _fallback(resolvedClub.name, textSecondary),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                resolvedClub.name,
                                style: AppTextStyles.titleMedium.copyWith(
                                  color: textPrimary,
                                ),
                              ),
                              if (resolvedClub.headName != null)
                                Text(
                                  'Head: ${resolvedClub.headName}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                ),
                              if (resolvedClub.memberCount > 0)
                                Text(
                                  '${resolvedClub.memberCount} members',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (resolvedClub.description != null &&
                        resolvedClub.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      LinkifiedText(
                        resolvedClub.description!,
                        style: TextStyle(
                          fontSize: 13,
                          color: textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isFollowing
                              ? textSecondary
                              : colorScheme.primary,
                          side: BorderSide(
                            color: isFollowing
                                ? borderColor
                                : colorScheme.primary,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                          ),
                        ),
                        onPressed: followLoading
                            ? null
                            : () => onToggleFollow(resolvedClub),
                        child: followLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isFollowing ? Icons.check : Icons.add,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    isFollowing ? 'Following' : 'Follow',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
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
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }

  Widget _defaultBanner(BuildContext context, String name) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF1F2438),
                  Color(0xFF171A26),
                  Color(0xFF282040),
                ]
              : const [
                  Color(0xFFE2E8F0),
                  Color(0xFFCBD5E1),
                  Color(0xFFDDE5F0),
                ],
        ),
      ),
      padding: const EdgeInsets.all(16),
      alignment: Alignment.bottomLeft,
      child: Text(
        name.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.4,
          color: (isDark ? AppColors.white : AppColors.textPrimaryLight)
              .withValues(alpha: 0.35),
        ),
      ),
    );
  }

  Widget _fallback(String name, Color textColor) {
    final words = name.trim().split(' ');
    final initials = words.length >= 2
        ? '${words[0][0]}${words[1][0]}'.toUpperCase()
        : name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.bold,
          fontSize: 20,
        ),
      ),
    );
  }
}

class _EditClubBrandingSheet extends ConsumerStatefulWidget {
  const _EditClubBrandingSheet({required this.club});
  final ClubModel club;

  @override
  ConsumerState<_EditClubBrandingSheet> createState() =>
      _EditClubBrandingSheetState();
}

class _EditClubBrandingSheetState
    extends ConsumerState<_EditClubBrandingSheet> {
  late final TextEditingController _descCtrl;
  PickedBinaryFile? _pickedCover;
  PickedBinaryFile? _pickedLogo;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.club.description ?? '');
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage({required bool isCover}) async {
    try {
      final picked = await ref
          .read(mediaUploadServiceProvider)
          .pickImages(allowMultiple: false);
      if (picked.isEmpty || !mounted) return;
      setState(() {
        if (isCover) {
          _pickedCover = picked.first;
        } else {
          _pickedLogo = picked.first;
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick image: $e')),
        );
      }
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final uploader = ref.read(mediaUploadServiceProvider);
      String? coverUrl = widget.club.coverUrl;
      String? logoUrl = widget.club.logoUrl;

      if (_pickedCover != null) {
        coverUrl = await uploader.uploadImage(
          _pickedCover!,
          bucket: 'communities',
          folder: 'clubs/${widget.club.id}/cover',
        );
      }
      if (_pickedLogo != null) {
        logoUrl = await uploader.uploadImage(
          _pickedLogo!,
          bucket: 'communities',
          folder: 'clubs/${widget.club.id}/logo',
        );
      }

      final desc = _descCtrl.text.trim();
      final isDev = ref.read(devModeProvider);
      if (isDev) {
        final updated = widget.club.copyWith(
          coverUrl: coverUrl,
          logoUrl: logoUrl,
          description: desc,
        );
        ref.read(devClubOverridesProvider.notifier).update((map) => {
              ...map,
              widget.club.id: updated,
            });
      } else {
        await ref.read(communitiesRepositoryProvider).updateClubBranding(
              clubId: widget.club.id,
              coverUrl: coverUrl,
              logoUrl: logoUrl,
              description: desc,
            );
      }

      ref.invalidate(clubsListProvider);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Club media updated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update club: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            Text(
              'Customize Club Page',
              style: AppTextStyles.titleMedium.copyWith(
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Cover Banner',
              style: TextStyle(
                fontSize: 12,
                color: textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            _ImagePickerPreviewBox(
              height: 120,
              width: double.infinity,
              pickedBytes: _pickedCover?.bytes,
              existingUrl: widget.club.coverUrl,
              placeholderLabel: 'Upload Club Cover Banner',
              onTap: () => _pickImage(isCover: true),
            ),
            const SizedBox(height: 14),
            Text(
              'Club Logo',
              style: TextStyle(
                fontSize: 12,
                color: textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            _ImagePickerPreviewBox(
              height: 88,
              width: 88,
              pickedBytes: _pickedLogo?.bytes,
              existingUrl: widget.club.logoUrl,
              placeholderLabel: 'Logo',
              onTap: () => _pickImage(isCover: false),
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _descCtrl,
              label: 'About Club',
              hint: 'Describe your club activities, links, or timings...',
              maxLines: 4,
            ),
            const SizedBox(height: 20),
            AppButton(
              label: 'Save Changes',
              isLoading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _ImagePickerPreviewBox extends StatelessWidget {
  const _ImagePickerPreviewBox({
    required this.height,
    required this.width,
    required this.pickedBytes,
    required this.existingUrl,
    required this.placeholderLabel,
    required this.onTap,
  });

  final double height;
  final double width;
  final Uint8List? pickedBytes;
  final String? existingUrl;
  final String placeholderLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: AppColors.adaptiveSurfaceVariant(brightness),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.adaptiveBorder(brightness)),
        ),
        clipBehavior: Clip.antiAlias,
        child: pickedBytes != null
            ? Image.memory(pickedBytes!, fit: BoxFit.cover)
            : (existingUrl != null
                ? SmartPostImage(url: existingUrl!, fit: BoxFit.cover)
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        color: textSecondary,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        placeholderLabel,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: textSecondary,
                        ),
                      ),
                    ],
                  )),
      ),
    );
  }
}
