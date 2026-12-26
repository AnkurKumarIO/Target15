import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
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
  bool _followLoading = false;

  Future<void> _toggleFollow(ClubModel club) async {
    setState(() => _followLoading = true);
    try {
      final followed = ref.read(clubFollowedIdsProvider).valueOrNull;
      await updateClubFollow(
          ref, club, !(followed?.contains(club.id) ?? club.isFollowing));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppErrorHandler.message(
                e, 'We couldn’t update your followed clubs. Try again.'))));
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
      body: ContentWidth(
          child: followedAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
            message: AppErrorHandler.message(
                e, 'We couldn’t load your club preferences.'),
            onRetry: () => ref.invalidate(clubFollowedIdsProvider)),
        data: (followedIds) {
          final isFollowing = followedIds.contains(widget.clubId);
          return GroupFeed(
            postsAsync: postsAsync,
            canPost: false,
            readOnly: true,
            allowDelete: false,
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
              isHead: isHead,
              onToggleFollow: _toggleFollow,
              onEditBranding: (club) => showClubBrandingEditor(context, club),
            ),
          );
        },
      )),
    );
  }
}

class _ClubHeader extends ConsumerWidget {
  const _ClubHeader({
    required this.clubId,
    required this.isFollowing,
    required this.followLoading,
    required this.canEditBranding,
    required this.isHead,
    required this.onToggleFollow,
    required this.onEditBranding,
  });

  final String clubId;
  final bool isFollowing;
  final bool followLoading;
  final bool canEditBranding;
  final bool isHead;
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

    return clubsAsync.when(
      loading: () => const SizedBox(
        height: 180,
        child: LoadingView(),
      ),
      error: (e, _) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Could not load club details.',
                style: TextStyle(color: textSecondary, fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(clubsListProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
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
                              errorWidget:
                                  _defaultBanner(context, resolvedClub.name),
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
                                    errorWidget: _fallback(
                                        resolvedClub.name, textSecondary),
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
                      const SizedBox(height: 8),
                      _ClubDescription(resolvedClub.description!),
                    ],
                    const SizedBox(height: 8),
                    Builder(
                      builder: (context) {
                        final followBtn = OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      isFollowing ? Icons.check : Icons.add,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                        child: Text(
                                      isFollowing ? 'Following' : 'Follow',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    )),
                                  ],
                                ),
                        );

                        final hasInstagram = resolvedClub.hasInstagram;
                        return Row(
                          children: [
                            Expanded(child: followBtn),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  foregroundColor: hasInstagram || isHead
                                      ? textPrimary
                                      : textSecondary,
                                  side: BorderSide(color: borderColor),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusMd,
                                    ),
                                  ),
                                ),
                                onPressed: () {
                                  if (hasInstagram) {
                                    openExternalUrl(
                                      context,
                                      resolvedClub.instagramUrl!,
                                    );
                                  } else if (isHead) {
                                    onEditBranding(resolvedClub);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Instagram link has not been added by the club head yet.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const InstagramLogoIcon(size: 18),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        !hasInstagram && isHead
                                            ? 'Add Instagram'
                                            : 'Instagram',
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (hasInstagram && isHead) ...[
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: 'Edit Instagram link',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: textSecondary,
                                ),
                                onPressed: () => onEditBranding(resolvedClub),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _defaultBanner(BuildContext context, String name) {
    return CampusBanner(
        facade: true,
        child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
                widthFactor: .54,
                child: Text(name,
                    style: AppTextStyles.titleLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis))));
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
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descCtrl;
  late final TextEditingController _instagramCtrl;
  PickedBinaryFile? _pickedCover;
  PickedBinaryFile? _pickedLogo;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.club.description ?? '');
    _instagramCtrl =
        TextEditingController(text: widget.club.instagramUrl ?? '');
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _instagramCtrl.dispose();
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
          SnackBar(
              content: Text(AppErrorHandler.message(
                  e, 'We couldn’t select that image. Choose another image.'))),
        );
      }
    }
  }

  Future<void> _save({required bool isHead}) async {
    if (!(_formKey.currentState?.validate() ?? true)) return;
    String? normalizedInstagram;
    if (isHead) {
      normalizedInstagram =
          ClubModel.normalizeInstagramUrl(_instagramCtrl.text);
    }

    setState(() => _saving = true);
    try {
      String? coverUrl = widget.club.coverUrl;
      String? logoUrl = widget.club.logoUrl;

      if (_pickedCover != null || _pickedLogo != null) {
        final uploader = ref.read(mediaUploadServiceProvider);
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
      }

      final desc = _descCtrl.text.trim();
      final isDev = ref.read(devModeProvider);
      if (isDev) {
        final updated = isHead
            ? widget.club.copyWith(
                coverUrl: coverUrl,
                logoUrl: logoUrl,
                description: desc,
                instagramUrl: normalizedInstagram,
              )
            : widget.club.copyWith(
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
              instagramUrl: normalizedInstagram,
              updateInstagram: isHead,
            );
      }

      ref.invalidate(clubsListProvider);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Club details updated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(
                  e, 'We couldn’t save the club profile. Please try again.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHead = ref.watch(isClubHeadProvider(widget.club.id));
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
        child: Form(
          key: _formKey,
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
              if (isHead) ...[
                const SizedBox(height: 14),
                AppTextField(
                  controller: _instagramCtrl,
                  label: 'Instagram Link',
                  hint: 'https://instagram.com/yourclub or @handle',
                  keyboardType: TextInputType.url,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(12),
                    child: InstagramLogoIcon(size: 18),
                  ),
                  validator: (val) {
                    try {
                      ClubModel.normalizeInstagramUrl(val);
                      return null;
                    } on FormatException catch (e) {
                      return e.message;
                    }
                  },
                ),
              ],
              const SizedBox(height: 20),
              AppButton(
                label: 'Save Changes',
                isLoading: _saving,
                onPressed: _saving ? null : () => _save(isHead: isHead),
              ),
            ],
          ),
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

/// Vector-drawn Instagram camera glyph with Instagram gradient background.
class InstagramLogoIcon extends StatelessWidget {
  const InstagramLogoIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _InstagramLogoPainter()),
    );
  }
}

class _InstagramLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outerRadius = Radius.circular(size.width * 0.24);
    final outerRRect = RRect.fromRectAndRadius(rect, outerRadius);

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          Color(0xFFFEDA75),
          Color(0xFFFA7E1E),
          Color(0xFFD62976),
          Color(0xFF962FBF),
          Color(0xFF4F5BD5),
        ],
      ).createShader(rect);
    canvas.drawRRect(outerRRect, bgPaint);

    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.09;

    final inset = size.width * 0.19;
    final innerRRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        inset,
        inset,
        size.width - inset,
        size.height - inset,
      ),
      Radius.circular(size.width * 0.16),
    );
    canvas.drawRRect(innerRRect, stroke);

    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width * 0.16,
      stroke,
    );

    final dotPaint = Paint()..color = Colors.white;
    canvas.drawCircle(
      Offset(size.width * 0.69, size.height * 0.31),
      size.width * 0.055,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ClubDescription extends StatefulWidget {
  const _ClubDescription(this.text);
  final String text;

  @override
  State<_ClubDescription> createState() => _ClubDescriptionState();
}

class _ClubDescriptionState extends State<_ClubDescription> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
        fontSize: 13,
        height: 1.5,
        color: AppColors.adaptiveTextSecondary(Theme.of(context).brightness));
    return LayoutBuilder(builder: (context, bounds) {
      final painter = TextPainter(
        text: TextSpan(
            text: widget.text,
            style: DefaultTextStyle.of(context).style.merge(style)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 3,
      )..layout(maxWidth: bounds.maxWidth);
      final long = painter.didExceedMaxLines;
      painter.dispose();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LinkifiedText(widget.text,
            style: style,
            maxLines: long && !expanded ? 3 : null,
            overflow:
                long && !expanded ? TextOverflow.ellipsis : TextOverflow.clip),
        if (long)
          TextButton(
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact),
              onPressed: () => setState(() => expanded = !expanded),
              child: Text(expanded ? 'Show less' : 'Read more')),
      ]);
    });
  }
}
