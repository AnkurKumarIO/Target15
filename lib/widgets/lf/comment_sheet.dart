import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/post_model.dart';
import '../../providers/feed_provider.dart';

class CommentSheet extends ConsumerStatefulWidget {
  const CommentSheet({
    super.key,
    required this.post,
    required this.userId,
    required this.userName,
  });

  final PostModel post;
  final String userId;
  final String userName;

  @override
  ConsumerState<CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends ConsumerState<CommentSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    try {
      await ref.read(feedProvider.notifier).addComment(
            widget.post.id,
            widget.userId,
            widget.userName,
            text,
          );
      if (!mounted) return;
      _controller.clear();
      FocusScope.of(context).unfocus();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppErrorHandler.message(error,
                'We couldn’t confirm your comment. Refresh before sending again.',
                submission: true))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = ref.watch(feedProvider).posts.firstWhere(
          (item) => item.id == widget.post.id,
          orElse: () => widget.post,
        );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.94,
      builder: (context, scrollController) => SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outline,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Text('Comments (${post.commentCount})',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            Expanded(
              child: post.comments.isEmpty
                  ? const Center(child: Text('No comments yet'))
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      itemCount: post.comments.length,
                      itemBuilder: (context, index) {
                        final comment = post.comments[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            child: Text(comment.userName.isEmpty
                                ? '?'
                                : comment.userName[0].toUpperCase()),
                          ),
                          title: Text(comment.userName),
                          subtitle: Text(comment.text),
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        hintText: 'Add a comment',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Send comment',
                    onPressed: _submit,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
