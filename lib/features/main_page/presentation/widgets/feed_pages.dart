import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/campus_feed_providers.dart';
import '../../data/campus_feed_repository.dart';
import '../../domain/campus_post_model.dart';
import 'campus_post_card.dart';

final _loader = Provider.autoDispose.family((ref, bool dashboard) => pageLoader(
    ref,
    dashboard: dashboard,
    search: dashboard
        ? ref.watch(dashboardSearchProvider)
        : ref.watch(campusSearchProvider)));

class FeedPages extends ConsumerStatefulWidget {
  const FeedPages(this.first, {super.key, this.dashboard = false});
  final List<CampusPostModel> first;
  final bool dashboard;
  @override
  ConsumerState<FeedPages> createState() => _FeedPagesState();
}

class _FeedPagesState extends ConsumerState<FeedPages> {
  final older = <CampusPostModel>[];
  bool done = false, busy = false, failed = false;
  int generation = 0;
  @override
  void didUpdateWidget(FeedPages old) {
    super.didUpdateWidget(old);
    if (old.first != widget.first) {
      generation++;
      older.clear();
      done = busy = failed = false;
    }
  }

  Future<void> next() async {
    if (!mounted || busy || done) return;
    final token = generation;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final rows = await ref.read(_loader(widget.dashboard))(
          older.isEmpty ? widget.first.last : older.last);
      if (!mounted || token != generation) return;
      setState(() {
        final ids = {
          for (final p in [...widget.first, ...older]) p.id
        };
        final fresh = rows.where((p) => ids.add(p.id)).toList();
        older.addAll(fresh);
        done = rows.length < CampusFeedRepository.pageSize || fresh.isEmpty;
      });
    } catch (_) {
      if (mounted && token == generation) setState(() => failed = true);
    } finally {
      if (mounted && token == generation) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.first.length + older.length;
    return SliverList.builder(
        itemCount: count +
            (!done && widget.first.length == CampusFeedRepository.pageSize
                ? 1
                : 0),
        itemBuilder: (context, i) {
          if (i == count) {
            if (failed) {
              return TextButton(
                  onPressed: next,
                  child: const Text('Retry loading older posts'));
            }
            final token = generation;
            if (!busy) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (token == generation) next();
              });
            }
            return const Center(
                child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(
                        semanticsLabel: 'Loading older campus announcements')));
          }
          final post = i < widget.first.length
              ? widget.first[i]
              : older[i - widget.first.length];
          return CampusPostCard(
              key: ValueKey(post.id),
              post: post,
              allowDelete: widget.dashboard,
              showMarkAsRead: !widget.dashboard,
              showReadCount: widget.dashboard);
        });
  }
}
