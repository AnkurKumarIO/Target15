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
                  icon: const Icon(Icons.close, size: 18, color: AppColors.textSecondary),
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
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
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
                  color: AppColors.border,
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
                leading: const Icon(Icons.clear_all, color: AppColors.textPrimary),
                title: const Text('All Clubs', style: TextStyle(color: AppColors.textPrimary)),
                trailing: currentClubId == null ? const Icon(Icons.check, color: AppColors.white) : null,
                onTap: () {
                  ref.read(campusFeedFilterProvider.notifier).state =
                      ref.read(campusFeedFilterProvider).copyWith(clubId: () => null);
                  Navigator.pop(context);
                },
              ),
              const Divider(color: AppColors.border),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: clubs.length,
                  itemBuilder: (context, i) {
                    final club = clubs[i];
                    final isSelected = club.id == currentClubId;
                    return ListTile(
                      title: Text(club.name, style: const TextStyle(color: AppColors.textPrimary)),
                      trailing: isSelected ? const Icon(Icons.check, color: AppColors.white) : null,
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.white : AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.white : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 13,
                color: isSelected ? AppColors.background : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColors.background : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
