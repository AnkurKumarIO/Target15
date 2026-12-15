import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/features/communities/data/communities_providers.dart';
import 'package:college_buddy/features/communities/domain/club_model.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/domain/campus_post_model.dart';

class FeedFilterBar extends ConsumerStatefulWidget {
  const FeedFilterBar({super.key});
  @override
  ConsumerState<FeedFilterBar> createState() => _FeedFilterBarState();
}

class _FeedFilterBarState extends ConsumerState<FeedFilterBar> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(campusFeedFilterProvider);
    final clubs = ref.watch(clubsListProvider).valueOrNull;
    final selectedClub = clubs?.where((c) => c.id == filter.clubId).firstOrNull;
    final active = filter.date != null || filter.clubId != null;
    final notifier = ref.read(campusFeedFilterProvider.notifier);
    void clear() {
      notifier.state = const FeedFilter();
      setState(() => _expanded = false);
    }

    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _FilterChip(
                    label: 'All',
                    isSelected: filter.kind == null && !active,
                    onTap: clear),
                for (final kind in PostKind.values)
                  _FilterChip(
                      label: kind.displayName,
                      isSelected: filter.kind == kind,
                      onTap: () => notifier.state = filter.copyWith(
                          kind: () => filter.kind == kind ? null : kind)),
                IconButton(
                    tooltip: 'Filter by club or date',
                    visualDensity: VisualDensity.compact,
                    isSelected: _expanded || active,
                    onPressed: () => setState(() => _expanded = !_expanded),
                    icon: Badge(
                        isLabelVisible: active,
                        child: const Icon(Icons.tune_rounded, size: 20))),
              ]),
          if (_expanded || active)
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (clubs != null && (_expanded || filter.clubId != null))
                        _FilterChip(
                            label: selectedClub?.name ?? 'Club',
                            isSelected: filter.clubId != null,
                            icon: Icons.groups_outlined,
                            onTap: () => _showClubPicker(
                                context, ref, clubs, filter.clubId)),
                      if (_expanded || filter.date != null)
                        _FilterChip(
                            label: filter.date == null
                                ? 'Date'
                                : MaterialLocalizations.of(context)
                                    .formatShortDate(filter.date!),
                            isSelected: filter.date != null,
                            icon: Icons.calendar_today_outlined,
                            onTap: () async {
                              final now = DateUtils.dateOnly(DateTime.now());
                              final first = DateUtils.addDaysToDate(now, -30),
                                  last = DateUtils.addDaysToDate(now, 90);
                              final initial = filter.date ?? now;
                              final picked = await showDatePicker(
                                  context: context,
                                  initialDate: initial.isBefore(first) ||
                                          initial.isAfter(last)
                                      ? now
                                      : initial,
                                  firstDate: first,
                                  lastDate: last);
                              if (picked != null && mounted) {
                                notifier.state =
                                    notifier.state.copyWith(date: () => picked);
                              }
                            }),
                      if (active || filter.kind != null)
                        TextButton(
                            onPressed: clear,
                            child: const Text('Reset Filters'))
                    ]))
        ]));
  }

  void _showClubPicker(BuildContext context, WidgetRef ref,
      List<ClubModel> clubs, String? currentClubId) {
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
                  ref.read(campusFeedFilterProvider.notifier).state = ref
                      .read(campusFeedFilterProvider)
                      .copyWith(clubId: () => null);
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
                      title:
                          Text(club.name, style: TextStyle(color: textPrimary)),
                      trailing: isSelected
                          ? Icon(Icons.check, color: colorScheme.primary)
                          : null,
                      onTap: () {
                        ref.read(campusFeedFilterProvider.notifier).state = ref
                            .read(campusFeedFilterProvider)
                            .copyWith(clubId: () => club.id);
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

    return Semantics(
        button: true,
        selected: isSelected,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: isSelected
                  ? (brightness == Brightness.dark
                      ? AppColors.gold
                      : AppColors.primary)
                  : AppColors.adaptiveCard(brightness),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected
                    ? (brightness == Brightness.dark
                        ? AppColors.gold
                        : AppColors.primary)
                    : borderColor,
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
                Flexible(
                    child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? colorScheme.onPrimary : mutedColor,
                  ),
                )),
              ],
            ),
          ),
        ));
  }
}
