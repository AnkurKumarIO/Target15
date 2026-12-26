import '../saved/saved_items.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';
import '../../providers/feed_provider.dart';
import '../auth/data/dev_auth_provider.dart';
import '../communities/data/communities_providers.dart';
import '../communities/data/communities_repository.dart';
import '../mentor/data/mentor_providers.dart';
import '../main_page/data/campus_feed_providers.dart';
import '../main_page/data/campus_feed_repository.dart';
import '../roles/presentation/role_provider.dart';

enum PostSource { campus, group, lostFound, broadcast }

bool canDeletePost({
  required PostSource source,
  required String? userId,
  required String authorId,
  required UserRolesState? roles,
  String? classId,
}) {
  if (userId == null) return false;
  if (source == PostSource.broadcast) return false;
  // Normal students can only delete their own Lost & Found posts.
  if (source == PostSource.lostFound) {
    return userId == authorId || roles?.isAdmin == true;
  }
  if (roles?.isAdmin == true) return true;
  if (roles?.hasAnyElevatedRole != true) return false;
  return switch (source) {
    PostSource.campus => roles?.isCouncilMember == true || userId == authorId,
    PostSource.group =>
      (classId != null && roles?.isCrOf(classId) == true) || userId == authorId,
    _ => false,
  };
}

bool watchCanDelete(WidgetRef ref, PostSource source, String authorId,
    {String? classId, bool authorOnly = false}) {
  if (source != PostSource.lostFound && ref.watch(studentViewModeProvider)) {
    return false;
  }
  final userId = ref.watch(currentUserProvider)?.id ??
      (authorOnly && ref.watch(devModeProvider) ? devUser.id : null);
  if (authorOnly && authorId != userId) return false;
  return canDeletePost(
    source: source,
    userId: userId,
    authorId: authorId,
    roles: ref.watch(effectiveUserRolesProvider).valueOrNull,
    classId: classId,
  );
}

Future<void> _remove(
    ProviderContainer scope, PostSource source, String id) async {
  final dev = scope.read(devModeProvider);
  switch (source) {
    case PostSource.campus:
      if (dev) {
        scope
            .read(deletedDevCampusIdsProvider.notifier)
            .update((ids) => {...ids, id});
      } else {
        await scope.read(campusFeedRepositoryProvider).deletePost(id);
      }
      scope.invalidate(campusFeedProvider);
      scope.invalidate(dashboardFeedProvider);
      scope.invalidate(myPostsProvider);
      scope.invalidate(pendingApprovalsProvider);
      scope.invalidate(postDetailProvider(id));
      scope.invalidate(postChangesProvider(id));
    case PostSource.group:
      if (dev) {
        scope
            .read(deletedDevGroupIdsProvider.notifier)
            .update((ids) => {...ids, id});
        scope
            .read(devGroupPostsProvider.notifier)
            .update((posts) => posts.where((post) => post.id != id).toList());
      } else {
        await scope.read(communitiesRepositoryProvider).deletePost(id);
      }
      scope.invalidate(classPostsProvider);
      scope.invalidate(departmentPostsProvider);
      scope.invalidate(clubPostsProvider);
      scope.invalidate(tnpPostsProvider);
      scope.invalidate(sportsPostsProvider);
      scope.invalidate(intramuralPostsProvider);
      scope.invalidate(mentorPostsProvider);
      scope.invalidate(menteeMentorPostsProvider);
      scope.invalidate(commonMentorPostsProvider);
    case PostSource.lostFound:
      await scope.read(feedProvider.notifier).deletePost(id);
    case PostSource.broadcast:
      final count = await scope
          .read(supabaseClientProvider)
          .rpc<int>('recall_admin_announcement', params: {'p_event_key': id});
      if (count == 0) throw StateError('Announcement unavailable');
      return;
  }
  if (dev) {
    final parent = switch (source) {
      PostSource.campus => SavedSource.campus,
      PostSource.group => SavedSource.group,
      PostSource.lostFound => SavedSource.lost,
      PostSource.broadcast => null,
    };
    scope.read(devSavedProvider.notifier).update((items) => Map.of(items)
      ..removeWhere((key, _) => key.id == id && key.source == parent));
  }
  scope.invalidate(savedKeysProvider);
  scope.invalidate(savedItemsProvider);
}

Future<bool> confirmPostDeletion(
    BuildContext context, PostSource source, String id, String title) async {
  final scope = ProviderScope.containerOf(context, listen: false);
  final recall = source == PostSource.broadcast;
  final messenger = ScaffoldMessenger.of(context);
  final deleted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DeleteDialog(
      title: title,
      recall: recall,
      group: source == PostSource.group,
      remove: () => _remove(scope, source, id),
    ),
  );
  if (deleted == true && messenger.mounted) {
    messenger.showSnackBar(SnackBar(
        content: Text(recall ? 'Announcement recalled.' : 'Post deleted.')));
  }
  return deleted == true;
}

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog(
      {required this.title,
      required this.recall,
      required this.group,
      required this.remove});
  final String title;
  final bool recall;
  final bool group;
  final Future<void> Function() remove;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.remove();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.recall
            ? 'Recall announcement?'
            : widget.group
                ? 'Delete Announcement?'
                : 'Delete post?'),
        content:
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Text(widget.recall
              ? 'Remove this message from all inboxes and cancel queued alerts. Alerts already sent to phones cannot be recalled.'
              : 'This will permanently remove the post for everyone. You can’t undo this.'),
          if (_failed) ...[
            const SizedBox(height: 12),
            Text(
                'Could not remove this item. It may already be gone, or you may no longer have permission.',
                style: TextStyle(color: colors.error)),
          ],
        ]),
        actions: [
          TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: colors.error, foregroundColor: colors.onError),
            onPressed: _busy ? null : _submit,
            child: Text(_busy
                ? 'Removing…'
                : widget.recall
                    ? 'Recall'
                    : 'Delete'),
          ),
        ],
      ),
    );
  }
}
