import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/club_model.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';

class FeedFilterBar extends ConsumerWidget {
  const FeedFilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(campusFeedFilterProvider);
    final clubsAsync = ref.watch(clubsListProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Horizontal filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              // All chip
              _FilterChip(
                label: 'All',
                isSelected: filter.kind == null && filter.clubId == null && filter.date == null,
                onTap: () {
                  ref.read(campusFeedFilterProvider.notifier).state = const FeedFilter();
                },
              ),
              const SizedBox(width: 8),

              // Kind chips
              ...PostKind.values.map((kind) {
                final isSelected = filter.kind == kind;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FilterChip(
                    label: kind.displayName,
                    isSelected: isSelected,
                    onTap: () {
                      ref.read(campusFeedFilterProvider.notifier).state = filter.copyWith(
                        kind: () => isSelected ? null : kind,
                      );
                    },
                  ),
                );
              }),

              // Club selector chip
              clubsAsync.maybeWhen(
                data: (clubs) {
                  final selectedClub = clubs.where((c) => c.id == filter.clubId).firstOrNull;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterChip(
                      label: selectedClub != null ? selectedClub.name : 'Club',
                      isSelected: selectedClub != null,
                      icon: Icons.groups_outlined,
                      onTap: () {
                        _showClubPicker(context, ref, clubs, filter.clubId);
                      },
                    ),
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),

              // Date picker chip
              _FilterChip(
                label: filter.date != null
                    ? '${filter.date!.day}/${filter.date!.month}'
                    : 'Date',
                isSelected: filter.date != null,
                icon: Icons.calendar_today_outlined,
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: filter.date ?? now,
                    firstDate: now.subtract(const Duration(days: 30)),
                    lastDate: now.add(const Duration(days: 90)),
                  );
                  if (picked != null) {
                    ref.read(campusFeedFilterProvider.notifier).state = filter.copyWith(
                      date: () => picked,
                    );
                  }
                },
              ),

              // Clear button if any filter active
              if (filter.kind != null || filter.clubId != null || filter.date != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Reset Filters',
                  icon: Icon(
                    Icons.close,
                    size: 18,
                    color: AppColors.adaptiveTextSecondary(Theme.of(context).brightness),
                  ),
                  onPressed: () {
                    ref.read(campusFeedFilterProvider.notifier).state = const FeedFilter();
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _showClubPicker(BuildContext context, WidgetRef ref, List<ClubModel> clubs, String? currentClubId) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Filter by Club',
                style: AppTextStyles.titleMedium,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.clear_all, color: textPrimary),
                title: Text('All Clubs', style: TextStyle(color: textPrimary)),
                trailing: currentClubId == null
                    ? Icon(Icons.check, color: colorScheme.primary)
                    : null,
                onTap: () {
                  ref.read(campusFeedFilterProvider.notifier).state =
                      ref.read(campusFeedFilterProvider).copyWith(clubId: () => null);
                  Navigator.pop(context);
                },
              ),
              Divider(color: borderColor),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: clubs.length,
                  itemBuilder: (context, i) {
                    final club = clubs[i];
                    final isSelected = club.id == currentClubId;
                    return ListTile(
                      title: Text(club.name, style: TextStyle(color: textPrimary)),
                      trailing: isSelected
                          ? Icon(Icons.check, color: colorScheme.primary)
                          : null,
                      onTap: () {
                        ref.read(campusFeedFilterProvider.notifier).state =
                            ref.read(campusFeedFilterProvider).copyWith(clubId: () => club.id);
                        Navigator.pop(context);
                      },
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
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final mutedColor = AppColors.adaptiveTextSecondary(brightness);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? colorScheme.primary : AppColors.adaptiveCard(brightness),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? colorScheme.primary : borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 13,
                color: isSelected ? colorScheme.onPrimary : mutedColor,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? colorScheme.onPrimary : mutedColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
