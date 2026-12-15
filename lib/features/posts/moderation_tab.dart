import '../../core/constants/design_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/widgets/loading_view.dart';
import '../roles/presentation/role_provider.dart';
import 'post_deletion.dart';

const _pageSize = 25;
typedef _Page = ({PostSource source, int offset});
typedef _Row = Map<String, dynamic>;

final _posts =
    FutureProvider.autoDispose.family<List<_Row>, _Page>((ref, page) async {
  final roles = ref.watch(effectiveUserRolesProvider).valueOrNull;
  if (roles == null ||
      !(roles.isAdmin ||
          (page.source == PostSource.campus && roles.isCouncilMember))) {
    return [];
  }
  final db = ref.watch(supabaseClientProvider);
  if (page.source == PostSource.broadcast) {
    return await db.rpc<List<_Row>>('admin_announcement_history',
        params: {'p_offset': page.offset});
  }
  final (table, columns) = switch (page.source) {
    PostSource.campus => (
        'posts',
        'title,body,kind,status,author_name,author_role,profiles!posts_author_id_fkey(full_name)'
      ),
    PostSource.group => (
        'group_posts',
        'title,body,group_type,author_name,author_role,profiles!group_posts_author_id_fkey(full_name)'
      ),
    PostSource.lostFound => (
        'lost_found_posts',
        'title,description,type,user_name'
      ),
    PostSource.broadcast => throw StateError('Use announcement history'),
  };
  return await db
      .from(table)
      .select('id,created_at,$columns')
      .order('created_at', ascending: false)
      .order('id', ascending: false)
      .range(page.offset, page.offset + _pageSize);
});

class ModerationTab extends ConsumerStatefulWidget {
  const ModerationTab({super.key});
  @override
  ConsumerState<ModerationTab> createState() => _ModerationTabState();
}

class _ModerationTabState extends ConsumerState<ModerationTab> {
  PostSource _source = PostSource.campus;
  int _offset = 0;

  @override
  Widget build(BuildContext context) {
    final isAdmin =
        ref.watch(effectiveUserRolesProvider).valueOrNull?.isAdmin == true;
    final source = isAdmin ? _source : PostSource.campus;
    final provider = _posts((source: source, offset: _offset));
    final posts = ref.watch(provider);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          Expanded(
              child: isAdmin
                  ? DropdownButton<PostSource>(
                      value: source,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                            value: PostSource.campus,
                            child: Text('Campus posts')),
                        DropdownMenuItem(
                            value: PostSource.group,
                            child: Text('Group announcements')),
                        DropdownMenuItem(
                            value: PostSource.lostFound,
                            child: Text('Lost & Found')),
                        DropdownMenuItem(
                            value: PostSource.broadcast,
                            child: Text('Admin announcements')),
                      ],
                      onChanged: (value) => setState(() {
                        _source = value!;
                        _offset = 0;
                      }),
                    )
                  : const Text('Campus posts',
                      style: AppTextStyles.titleLarge)),
          IconButton(
              tooltip: 'Refresh posts',
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(provider)),
        ]),
      ),
      Expanded(
          child: posts.when(
        loading: () => const LoadingView(),
        error: (_, __) => const Center(
            child: Text('Could not load posts. Tap refresh to try again.')),
        data: (rows) => rows.isEmpty
            ? const Center(child: Text('No posts here.'))
            : ListView.separated(
                key: ValueKey((source, _offset)),
                itemCount: rows.length.clamp(0, _pageSize),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final row = rows[index];
                  final body = (row['body'] ?? row['description']) as String;
                  final title = (row['title'] as String?)?.trim() ?? '';
                  final recall = source == PostSource.broadcast;
                  final date =
                      DateTime.parse(row['created_at'] as String).toLocal();
                  final locale = MaterialLocalizations.of(context);
                  final details = [
                    row['author_name'] ??
                        row['profiles']?['full_name'] ??
                        row['user_name'],
                    if (source == PostSource.lostFound)
                      'Student'
                    else
                      row['author_role'],
                    row['group_type'] ?? row['kind'] ?? row['type'],
                    row['status'],
                    locale.formatShortDate(date),
                    locale.formatTimeOfDay(TimeOfDay.fromDateTime(date)),
                  ].whereType<String>().join(' · ');
                  return Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        titleTextStyle: AppTextStyles.titleSmall.copyWith(
                            color: Theme.of(context).colorScheme.onSurface),
                        title: Text(title.isEmpty ? body : title,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(details),
                        trailing: IconButton(
                          tooltip:
                              recall ? 'Recall announcement' : 'Delete post',
                          icon: Icon(recall ? Icons.undo : Icons.delete_outline,
                              color: Theme.of(context).colorScheme.error),
                          onPressed: () async {
                            final deleted = await confirmPostDeletion(
                                context,
                                source,
                                row['id'] as String,
                                title.isEmpty ? body : '$title\n$body');
                            if (!mounted || !deleted) return;
                            ref.invalidate(provider);
                            if (rows.length == 1 && _offset > 0) {
                              setState(() => _offset -= _pageSize);
                            }
                          },
                        ),
                        onTap: () => showDialog<void>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                                  scrollable: true,
                                  title: Text(title.isEmpty ? details : title),
                                  content: Text(body),
                                  actions: [
                                    TextButton(
                                        onPressed: () => Navigator.pop(ctx),
                                        child: const Text('Close'))
                                  ],
                                )),
                      ));
                },
              ),
      )),
      if (_offset > 0 || (posts.valueOrNull?.length ?? 0) > _pageSize)
        SafeArea(
            top: false,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                  tooltip: 'Previous page',
                  onPressed: _offset > 0
                      ? () => setState(() => _offset -= _pageSize)
                      : null,
                  icon: const Icon(Icons.chevron_left)),
              Text('Page ${_offset ~/ _pageSize + 1}'),
              IconButton(
                  tooltip: 'Next page',
                  onPressed: (posts.valueOrNull?.length ?? 0) > _pageSize
                      ? () => setState(() => _offset += _pageSize)
                      : null,
                  icon: const Icon(Icons.chevron_right)),
            ])),
    ]);
  }
}
