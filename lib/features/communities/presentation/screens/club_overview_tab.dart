import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/dashboard_cards.dart';
import 'package:college_buddy/core/widgets/post_media_widgets.dart';
import '../../data/communities_providers.dart';
import '../../domain/club_model.dart';
import 'club_detail_screen.dart';

class ClubOverviewTab extends ConsumerWidget {
  const ClubOverviewTab(
      {super.key,
      required this.clubId,
      required this.club,
      required this.isHead,
      required this.canPost,
      required this.onMembers,
      required this.onCore,
      required this.onPosts,
      required this.onAdd,
      required this.onPost,
      required this.onCampusPost});
  final String clubId;
  final ClubModel? club;
  final bool isHead, canPost;
  final VoidCallback onMembers, onCore, onPosts, onPost, onCampusPost;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final roster = ref.watch(clubMembersProvider(clubId));
    final stats = ref.watch(clubStatsProvider(clubId));
    final posts = ref.watch(clubPostsProvider(clubId));
    final members = roster.valueOrNull;
    final latest = posts.valueOrNull?.firstOrNull;
    final selected = club;
    final logo = selected?.logoUrl;
    final primary = colors.primary;
    final placeholder = Icon(Icons.groups_rounded,
        color: AppColors.bannerGold(Theme.of(context).brightness), size: 28);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(clubsListProvider);
        ref.invalidate(clubMembersProvider(clubId));
        ref.invalidate(clubStatsProvider(clubId));
        ref.invalidate(clubPostsProvider(clubId));
        try {
          await Future.wait([
            ref.read(clubsListProvider.future),
            ref.read(clubMembersProvider(clubId).future),
            ref.read(clubStatsProvider(clubId).future),
            ref.read(clubPostsProvider(clubId).future),
          ]);
        } catch (_) {
          // Each failed provider has an unavailable state below.
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.screenPadding,
        children: [
          CampusBanner(
            child: Row(children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    color: Colors.white.withValues(alpha: .1),
                    width: 50,
                    height: 50,
                    child: logo == null || logo.isEmpty
                        ? placeholder
                        : SmartPostImage(url: logo, errorWidget: placeholder),
                  )),
              AppSpacing.gapW12,
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(selected?.name ?? 'Club overview',
                        style: AppTextStyles.titleLarge),
                    Text(isHead ? 'Club Head' : 'Core Member',
                        style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.bannerGold(
                                Theme.of(context).brightness))),
                  ])),
              if (selected != null)
                IconButton(
                    tooltip: 'Edit club profile',
                    icon: Icon(Icons.edit_outlined,
                        color:
                            AppColors.bannerGold(Theme.of(context).brightness),
                        size: 20),
                    onPressed: () => showClubBrandingEditor(context, selected)),
            ]),
          ),
          if (!isHead) ...[
            AppSpacing.gapH12,
            Text(
                "You can add new members from the club's followers. Only the club head can promote, demote, or remove members.",
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant)),
          ],
          AppSpacing.gapH16,
          Row(children: [
            Expanded(
                child: DashboardMetric(
                    icon: Icons.groups_outlined,
                    accentColor: AppColors.adaptiveInfo(theme.brightness),
                    value: members?.length.toString() ?? '—',
                    label: 'Total members',
                    onTap: onMembers)),
            AppSpacing.gapW12,
            Expanded(
                child: DashboardMetric(
                    icon: Icons.star_border_rounded,
                    accentColor: AppColors.accentInk(theme.brightness),
                    value: members
                            ?.where((m) => m.isCoreMember)
                            .length
                            .toString() ??
                        '—',
                    label: 'Core members',
                    onTap: onCore)),
          ]),
          AppSpacing.gapH12,
          Row(children: [
            Expanded(
                child: DashboardMetric(
                    icon: Icons.person_add_outlined,
                    accentColor:
                        AppColors.adaptiveTextSecondary(theme.brightness),
                    value: stats.valueOrNull?.followers.toString() ?? '—',
                    label: 'Followers',
                    onTap: onAdd)),
            AppSpacing.gapW12,
            Expanded(
                child: DashboardMetric(
                    icon: Icons.campaign_outlined,
                    accentColor: primary,
                    value: posts.valueOrNull?.length.toString() ?? '—',
                    label: 'Published posts',
                    onTap: onPosts)),
          ]),
          if (roster.hasError ||
              stats.hasError ||
              posts.hasError ||
              ref.watch(clubsListProvider).hasError)
            const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                    'Some club information is unavailable. Pull down to refresh.')),
          AppSpacing.gapH16,
          if (canPost) ...[
            AppButton(
                label: 'Post club update',
                icon: const Icon(Icons.post_add_rounded, size: 18),
                onPressed: onPost),
            AppSpacing.gapH8,
          ],
          AppButton(
              label: 'Add Member',
              variant: canPost
                  ? AppButtonVariant.secondary
                  : AppButtonVariant.primary,
              icon: const Icon(Icons.person_add_alt, size: 18),
              onPressed: onAdd),
          if (canPost) ...[
            AppSpacing.gapH8,
            AppButton(
                label: 'Post campus announcement',
                variant: AppButtonVariant.secondary,
                icon: const Icon(Icons.campaign_outlined, size: 18),
                onPressed: onCampusPost),
          ],
          AppSpacing.gapH16,
          DashboardAction(
              icon: Icons.manage_accounts_outlined,
              accentColor: AppColors.adaptiveInfo(theme.brightness),
              title: isHead ? 'Manage members' : 'View members',
              subtitle: isHead
                  ? 'Review roles and posting permissions'
                  : 'Search the club roster',
              onTap: onMembers),
          AppSpacing.gapH8,
          DashboardAction(
              icon: Icons.campaign_outlined,
              accentColor: primary,
              title: 'Latest club post',
              subtitle: latest == null
                  ? (posts.hasValue
                      ? 'No updates published yet'
                      : 'Open club posts')
                  : (latest.title?.trim().isNotEmpty == true
                      ? latest.title!
                      : 'View the latest update'),
              onTap: onPosts),
          if (selected != null && (selected.hasInstagram || isHead)) ...[
            AppSpacing.gapH8,
            _ClubInstagramCard(
              club: selected,
              isHead: isHead,
              onEdit: () => showClubBrandingEditor(context, selected),
              onOpen: () => openExternalUrl(context, selected.instagramUrl!),
            ),
          ],
          AppSpacing.gapH16,
        ],
      ),
    );
  }
}

class _ClubInstagramCard extends StatelessWidget {
  const _ClubInstagramCard({
    required this.club,
    required this.isHead,
    required this.onEdit,
    required this.onOpen,
  });

  final ClubModel club;
  final bool isHead;
  final VoidCallback onEdit;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.adaptiveCard(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          const InstagramLogoIcon(size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  club.hasInstagram ? 'Instagram' : 'Add Club Instagram',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                Text(
                  club.hasInstagram
                      ? club.instagramUrl!
                      : 'Add your club Instagram link so students can visit it',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
          if (club.hasInstagram)
            TextButton(
              onPressed: onOpen,
              child: const Text('Open'),
            ),
          if (isHead)
            IconButton(
              tooltip: club.hasInstagram
                  ? 'Edit Instagram link'
                  : 'Add Instagram link',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                club.hasInstagram ? Icons.edit_outlined : Icons.add_link,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              onPressed: onEdit,
            ),
        ],
      ),
    );
  }
}
