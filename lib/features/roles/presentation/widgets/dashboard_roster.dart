import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/features/posts/feed_search.dart';
import 'package:material_ui/material_ui.dart';

/// Keep search in reach while the filters and roster scroll together, even
/// when the keyboard occupies most of the available height.
class DashboardRoster extends StatelessWidget {
  const DashboardRoster(
      {super.key,
      required this.search,
      required this.header,
      required this.onRefresh,
      required this.itemCount,
      required this.itemBuilder,
      required this.empty});
  final Widget search;
  final Widget header;
  final EmptyView empty;
  final RefreshCallback onRefresh;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, bounds) {
        final compact = bounds.maxHeight < 200;
        return RefreshIndicator(
            onRefresh: onRefresh,
            child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  PinnedFeedSearch(child: search),
                  if (compact && itemCount == 0)
                    SliverToBoxAdapter(
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            child: Text(empty.title,
                                style: AppTextStyles.titleSmall))),
                  SliverToBoxAdapter(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: header)),
                  if (itemCount == 0 && !compact)
                    SliverFillRemaining(hasScrollBody: false, child: empty),
                  if (itemCount > 0)
                    SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        sliver: SliverList.separated(
                            itemCount: itemCount,
                            itemBuilder: itemBuilder,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: AppSpacing.cardGap))),
                ]));
      });
}
