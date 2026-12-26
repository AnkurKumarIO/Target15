import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/attachment_access.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/widgets/post_media_widgets.dart';
import '../../models/post_model.dart';
import '../../providers/feed_provider.dart';
import '../../widgets/lf/feed_card.dart';
import '../communities/domain/group_post_model.dart';
import '../communities/presentation/screens/group_post_detail_screen.dart';
import '../main_page/data/campus_feed_providers.dart';
import '../main_page/domain/campus_post_model.dart' show CampusPostModel;
import '../main_page/presentation/screens/event_detail_screen.dart';
import 'save_button.dart';
import 'saved_items.dart';

class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});
  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen>
    with WidgetsBindingObserver {
  final search = TextEditingController();
  SavedKind? kind;
  String? source;
  DateTimeRange? dates;
  SavedKey? opening;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  void _reload() {
    ref.invalidate(savedItemsProvider);
    ref.invalidate(savedKeysProvider);
  }

  Future<void> _open(SavedItem entry) async {
    if (opening != null) return;
    setState(() => opening = entry.key);
    try {
      final repo = ref.read(savedRepositoryProvider);
      final item = repo == null ? entry : await repo.resolve(entry.rowId!);
      if (!mounted || repo != ref.read(savedRepositoryProvider)) return;
      if (item == null) {
        _reload();
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This item is no longer available.')));
        return;
      }
      if (item.key.kind == SavedKind.document) {
        final url = await AttachmentAccess.resolve(item.file!.url);
        if (mounted) await openExternalUrl(context, url);
        return;
      }
      if (item.key.kind == SavedKind.link) {
        await openExternalUrl(context, item.link!.normalizedUrl);
        return;
      }
      final screen = switch (item.post) {
        GroupPostModel post => GroupPostDetailScreen(post: post),
        CampusPostModel post => EventDetailScreen(postId: post.id),
        PostModel post => _LostDetail(post),
        _ => throw StateError('Unavailable'),
      };
      if (item.post is CampusPostModel) {
        ref.invalidate(postDetailProvider(item.key.id));
      }
      await Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));
      if (mounted) _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Couldn’t open this item. Check your connection or refresh Saved Items.')));
      }
    } finally {
      if (mounted) setState(() => opening = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(savedItemsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Saved Items'), actions: [
        IconButton(
            tooltip: 'Refresh',
            onPressed: _reload,
            icon: const Icon(Icons.refresh)),
      ]),
      body: SafeArea(
          child: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
            child: TextButton(
                onPressed: _reload,
                child: const Text('Couldn’t load Saved Items. Retry'))),
        data: _list,
      )),
    );
  }

  Widget _list(List<SavedItem> items) {
    final sources = items.map((i) => i.sourceLabel).toSet().toList()..sort();
    final local = MaterialLocalizations.of(context);
    final filtered = items.where((item) {
      final date = DateUtils.dateOnly(item.savedAt);
      return (kind == null || item.key.kind == kind) &&
          (source == null || item.sourceLabel == source) &&
          (dates == null ||
              (!date.isBefore(dates!.start) && !date.isAfter(dates!.end))) &&
          item.matches(search.text);
    }).toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    const kinds = <SavedKind?, String>{
      null: 'All',
      SavedKind.post: 'Posts',
      SavedKind.document: 'Documents',
      SavedKind.link: 'Links'
    };
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                hintText: 'Search saved items',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(search.clear))),
          )),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final entry in kinds.entries)
              Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                      label: Text(entry.value),
                      showCheckmark: false,
                      selected: kind == entry.key,
                      onSelected: (_) => setState(() => kind = entry.key))),
          ])),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(
                child: PopupMenuButton<String>(
                    tooltip: 'Filter by source',
                    onSelected: (v) =>
                        setState(() => source = v.isEmpty ? null : v),
                    itemBuilder: (_) => [
                          const PopupMenuItem(
                              value: '', child: Text('All sources')),
                          for (final s in sources)
                            PopupMenuItem(value: s, child: Text(s))
                        ],
                    child: Row(children: [
                      Flexible(
                          child: Text(source ?? 'All sources',
                              overflow: TextOverflow.ellipsis)),
                      const Icon(Icons.arrow_drop_down)
                    ]))),
            if (dates != null)
              IconButton(
                  tooltip: 'Clear dates',
                  onPressed: () => setState(() => dates = null),
                  icon: const Icon(Icons.close)),
            TextButton.icon(
                icon: const Icon(Icons.date_range_outlined, size: 18),
                label: Text(dates == null ? 'Date saved' : 'Dates selected'),
                onPressed: () async {
                  final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                      initialDateRange: dates);
                  if (mounted && range != null) setState(() => dates = range);
                }),
          ])),
      Expanded(
          child: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await ref.read(savedItemsProvider.future);
        },
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: filtered.isEmpty ? 1 : filtered.length,
          itemBuilder: (context, index) {
            if (filtered.isEmpty) {
              return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(children: [
                    const Icon(Icons.bookmark_outline, size: 44),
                    const SizedBox(height: 12),
                    Text(
                        items.isEmpty
                            ? 'Save a post, document or link to find it here. Only you can see your saved items.'
                            : 'No saved items match your search.',
                        textAlign: TextAlign.center),
                    if (items.isNotEmpty)
                      TextButton(
                          onPressed: () => setState(() {
                                search.clear();
                                kind = null;
                                source = null;
                                dates = null;
                              }),
                          child: const Text('Clear filters')),
                  ]));
            }
            final item = filtered[index];
            final day = DateUtils.dateOnly(item.savedAt);
            final header = index == 0 ||
                !DateUtils.isSameDay(day, filtered[index - 1].savedAt);
            final today = DateUtils.isSameDay(day, DateTime.now());
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (header)
                    Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(
                            today ? 'Today' : local.formatMediumDate(day),
                            style: Theme.of(context).textTheme.titleSmall)),
                  ListTile(
                    leading: opening == item.key
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(switch (item.key.kind) {
                            SavedKind.post => Icons.article_outlined,
                            SavedKind.document => Icons.description_outlined,
                            SavedKind.link => Icons.link
                          }),
                    title: Text(item.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        [
                          item.sourceLabel,
                          if (item.key.kind != SavedKind.post) item.postTitle
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    trailing: SaveButton(item.post,
                        key: ValueKey(item.key), savedItem: item),
                    onTap: () => _open(item),
                  ),
                ]);
          },
        ),
      )),
    ]);
  }
}

class _LostDetail extends ConsumerWidget {
  const _LostDetail(this.original);
  final PostModel original;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final feed = ref.watch(feedProvider);
    final post = feed.posts.where((p) => p.id == original.id).firstOrNull;
    return Scaffold(
        appBar: AppBar(title: const Text('Lost & Found')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          if (post == null && !feed.isLoading && feed.error == null)
            const Text('Post unavailable')
          else
            FeedCard(
                post: post ?? original,
                currentUserId: user?.id ?? '',
                currentUserName:
                    user?.email?.split('@').first ?? 'Campus member'),
        ]));
  }
}
