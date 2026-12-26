import 'dart:async';

import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Read receipt summary for a single campus post or group post.
@immutable
class PostReadStats {
  const PostReadStats({
    required this.isRead,
    required this.readCount,
  });

  static const empty = PostReadStats(isRead: false, readCount: 0);

  final bool isRead;
  final int readCount;

  factory PostReadStats.fromJson(Map<String, dynamic> json) {
    final rawCount = json['read_count'];
    final parsedCount = switch (rawCount) {
      int v => v,
      num v => v.toInt(),
      String v => int.tryParse(v) ?? 0,
      _ => 0,
    };
    return PostReadStats(
      isRead: json['is_read'] == true,
      readCount: parsedCount < 0 ? 0 : parsedCount,
    );
  }

  PostReadStats copyWith({bool? isRead, int? readCount}) {
    return PostReadStats(
      isRead: isRead ?? this.isRead,
      readCount: readCount ?? this.readCount,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is PostReadStats &&
        other.isRead == isRead &&
        other.readCount == readCount;
  }

  @override
  int get hashCode => Object.hash(isRead, readCount);
}

enum ReadReceiptTarget {
  campusPost,
  groupPost,
}

abstract class PostReadRepository {
  Future<PostReadStats> getCampusPostStats(String postId);
  Future<PostReadStats> getGroupPostStats(String postId);
  Future<void> markCampusPostRead(String postId);
  Future<void> markGroupPostRead(String postId);
}

class SupabasePostReadRepository implements PostReadRepository {
  SupabasePostReadRepository(this._client);

  final SupabaseClient _client;

  final Map<String, List<Completer<PostReadStats>>> _pendingCampus = {};
  final Map<String, List<Completer<PostReadStats>>> _pendingGroup = {};
  bool _campusFlushScheduled = false;
  bool _groupFlushScheduled = false;

  @override
  Future<PostReadStats> getCampusPostStats(String postId) {
    final completer = Completer<PostReadStats>();
    _pendingCampus.putIfAbsent(postId, () => []).add(completer);
    if (!_campusFlushScheduled) {
      _campusFlushScheduled = true;
      Future.microtask(_flushCampusBatch);
    }
    return completer.future;
  }

  @override
  Future<PostReadStats> getGroupPostStats(String postId) {
    final completer = Completer<PostReadStats>();
    _pendingGroup.putIfAbsent(postId, () => []).add(completer);
    if (!_groupFlushScheduled) {
      _groupFlushScheduled = true;
      Future.microtask(_flushGroupBatch);
    }
    return completer.future;
  }

  Future<void> _flushCampusBatch() async {
    _campusFlushScheduled = false;
    final batch = Map<String, List<Completer<PostReadStats>>>.from(
      _pendingCampus,
    );
    _pendingCampus.clear();
    await _runBatchRpc(
      rpcName: 'get_campus_post_read_stats',
      batch: batch,
    );
  }

  Future<void> _flushGroupBatch() async {
    _groupFlushScheduled = false;
    final batch = Map<String, List<Completer<PostReadStats>>>.from(
      _pendingGroup,
    );
    _pendingGroup.clear();
    await _runBatchRpc(
      rpcName: 'get_group_post_read_stats',
      batch: batch,
    );
  }

  Future<void> _runBatchRpc({
    required String rpcName,
    required Map<String, List<Completer<PostReadStats>>> batch,
  }) async {
    if (batch.isEmpty) return;

    final statsById = <String, PostReadStats>{};
    try {
      final rows = await _client.rpc<dynamic>(
        rpcName,
        params: {'p_post_ids': batch.keys.toList()},
      );
      if (rows is List) {
        for (final row in rows) {
          if (row is Map) {
            final map = Map<String, dynamic>.from(row);
            final id = map['post_id'] as String?;
            if (id != null && id.isNotEmpty) {
              statsById[id] = PostReadStats.fromJson(map);
            }
          }
        }
      }
    } catch (e) {
      // Keep feed rendering resilient even if receipts RPC is temporarily unreachable
      // or migration has not been applied yet.
      debugPrint('Failed loading $rpcName: $e');
    }

    for (final entry in batch.entries) {
      final result = statsById[entry.key] ?? PostReadStats.empty;
      for (final completer in entry.value) {
        if (!completer.isCompleted) {
          completer.complete(result);
        }
      }
    }
  }

  @override
  Future<void> markCampusPostRead(String postId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client.from('post_reads').upsert(
      {'post_id': postId, 'user_id': userId},
      onConflict: 'post_id,user_id',
      ignoreDuplicates: true,
    );
  }

  @override
  Future<void> markGroupPostRead(String postId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client.from('group_post_reads').upsert(
      {'group_post_id': postId, 'user_id': userId},
      onConflict: 'group_post_id,user_id',
      ignoreDuplicates: true,
    );
  }
}

/// In-memory repository for dev preview mode and tests.
class PreviewPostReadRepository implements PostReadRepository {
  PreviewPostReadRepository({
    String Function()? getCurrentUserId,
    Map<String, Set<String>>? initialCampusReads,
    Map<String, Set<String>>? initialGroupReads,
  })  : _getCurrentUserId = getCurrentUserId ?? (() => devUser.id),
        _campusReads = {
          if (initialCampusReads != null)
            for (final e in initialCampusReads.entries)
              e.key: Set<String>.from(e.value),
        },
        _groupReads = {
          if (initialGroupReads != null)
            for (final e in initialGroupReads.entries)
              e.key: Set<String>.from(e.value),
        };

  final String Function() _getCurrentUserId;
  final Map<String, Set<String>> _campusReads;
  final Map<String, Set<String>> _groupReads;

  @override
  Future<PostReadStats> getCampusPostStats(String postId) async {
    final uid = _getCurrentUserId();
    final readers = _campusReads[postId] ?? const <String>{};
    return PostReadStats(
      isRead: readers.contains(uid),
      readCount: readers.length,
    );
  }

  @override
  Future<PostReadStats> getGroupPostStats(String postId) async {
    final uid = _getCurrentUserId();
    final readers = _groupReads[postId] ?? const <String>{};
    return PostReadStats(
      isRead: readers.contains(uid),
      readCount: readers.length,
    );
  }

  @override
  Future<void> markCampusPostRead(String postId) async {
    final uid = _getCurrentUserId();
    _campusReads.putIfAbsent(postId, () => <String>{}).add(uid);
  }

  @override
  Future<void> markGroupPostRead(String postId) async {
    final uid = _getCurrentUserId();
    _groupReads.putIfAbsent(postId, () => <String>{}).add(uid);
  }
}

final postReadRepositoryProvider = Provider<PostReadRepository>((ref) {
  if (ref.watch(devModeProvider)) {
    return PreviewPostReadRepository(
      getCurrentUserId: () => ref.read(currentUserProvider)?.id ?? devUser.id,
    );
  }
  return SupabasePostReadRepository(ref.watch(supabaseClientProvider));
});

final campusPostReadStatsProvider =
    FutureProvider.autoDispose.family<PostReadStats, String>((ref, postId) {
  return ref.watch(postReadRepositoryProvider).getCampusPostStats(postId);
});

final groupPostReadStatsProvider =
    FutureProvider.autoDispose.family<PostReadStats, String>((ref, postId) {
  return ref.watch(postReadRepositoryProvider).getGroupPostStats(postId);
});

/// Renders either the recipient "Mark as read" / "Read" action pill, the
/// sender/dashboard "Seen by X" count pill, or both depending on context.
class PostReadReceiptControl extends ConsumerStatefulWidget {
  const PostReadReceiptControl({
    super.key,
    required this.target,
    required this.postId,
    this.showMarkAsRead = true,
    this.showReadCount = false,
  });

  final ReadReceiptTarget target;
  final String postId;
  final bool showMarkAsRead;
  final bool showReadCount;

  @override
  ConsumerState<PostReadReceiptControl> createState() =>
      _PostReadReceiptControlState();
}

class _PostReadReceiptControlState
    extends ConsumerState<PostReadReceiptControl> {
  bool _submitting = false;
  bool? _optimisticRead;

  Future<void> _handleMarkAsRead() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _optimisticRead = true;
    });

    try {
      final repo = ref.read(postReadRepositoryProvider);
      switch (widget.target) {
        case ReadReceiptTarget.campusPost:
          await repo.markCampusPostRead(widget.postId);
          ref.invalidate(campusPostReadStatsProvider(widget.postId));
        case ReadReceiptTarget.groupPost:
          await repo.markGroupPostRead(widget.postId);
          ref.invalidate(groupPostReadStatsProvider(widget.postId));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _optimisticRead = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppErrorHandler.message(e, 'Could not mark message as read.'),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.showMarkAsRead && !widget.showReadCount) {
      return const SizedBox.shrink();
    }

    final statsAsync = switch (widget.target) {
      ReadReceiptTarget.campusPost =>
        ref.watch(campusPostReadStatsProvider(widget.postId)),
      ReadReceiptTarget.groupPost =>
        ref.watch(groupPostReadStatsProvider(widget.postId)),
    };

    final stats = statsAsync.valueOrNull ?? PostReadStats.empty;
    final isLoaded = statsAsync.hasValue || statsAsync.hasError;
    final isRead = (_optimisticRead ?? false) || stats.isRead;
    final displayCount = stats.readCount;

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (widget.showReadCount) _SeenByCountPill(count: displayCount),
        if (widget.showMarkAsRead)
          Opacity(
            opacity: isLoaded || _optimisticRead == true ? 1 : 0.6,
            child: _MarkAsReadPill(
              isRead: isRead,
              isSubmitting: _submitting,
              onTap: (isRead || !isLoaded) ? null : _handleMarkAsRead,
            ),
          ),
      ],
    );
  }
}

class _SeenByCountPill extends StatelessWidget {
  const _SeenByCountPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final surfaceVariant = AppColors.adaptiveSurfaceVariant(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: surfaceVariant,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.visibility_outlined,
            size: 14,
            color: textSecondary,
          ),
          const SizedBox(width: 5),
          Flexible(
              child: Text(
            'Seen by $count',
            style: TextStyle(
              color: textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          )),
        ],
      ),
    );
  }
}

class _MarkAsReadPill extends StatelessWidget {
  const _MarkAsReadPill({
    required this.isRead,
    required this.isSubmitting,
    required this.onTap,
  });

  final bool isRead;
  final bool isSubmitting;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final successColor = AppColors.adaptiveSuccess(brightness);
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isRead
                ? successColor.withValues(alpha: 0.14)
                : colorScheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color:
                  isRead ? successColor.withValues(alpha: 0.45) : borderColor,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isRead ? Icons.done_all_rounded : Icons.mark_chat_read_outlined,
                size: 14,
                color: isRead ? successColor : textPrimary,
              ),
              const SizedBox(width: 5),
              Flexible(
                  child: Text(
                isRead ? 'Read' : 'Mark as read',
                style: TextStyle(
                  color: isRead ? successColor : textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              )),
            ],
          ),
        ),
      ),
    );
  }
}
