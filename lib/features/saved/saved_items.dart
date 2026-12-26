import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/models/post_attachment.dart';
import '../../core/supabase/supabase_client.dart';
import '../../models/post_model.dart' as lf;
import '../auth/data/dev_auth_provider.dart';
import '../communities/domain/group_post_model.dart';
import '../main_page/domain/campus_post_model.dart';

enum SavedKind { post, document, link }

enum SavedSource {
  campus('campus_id'),
  group('group_id'),
  lost('lost_id');

  const SavedSource(this.column);
  final String column;
}

typedef SavedKey = ({
  SavedSource source,
  String id,
  SavedKind kind,
  String url
});

class SavedItem {
  const SavedItem._(this.key, this.post, this.savedAt, [this.rowId]);
  factory SavedItem.forPost(Object post,
      {SavedKind kind = SavedKind.post, String url = '', DateTime? date}) {
    final (source, id) = switch (post) {
      CampusPostModel p => (SavedSource.campus, p.id),
      GroupPostModel p => (SavedSource.group, p.id),
      lf.PostModel p => (SavedSource.lost, p.id),
      _ => throw ArgumentError('Unsupported post'),
    };
    return SavedItem._((source: source, id: id, kind: kind, url: url), post,
        date ?? DateTime.now());
  }

  final String? rowId;
  final SavedKey key;
  final Object post;
  final DateTime savedAt;

  static SavedKey keyFromJson(Map<String, dynamic> row) {
    final source = SavedSource.values.singleWhere((s) => row[s.column] != null);
    return (
      source: source,
      id: row[source.column] as String,
      kind: SavedKind.values.byName(row['kind'] as String),
      url: row['resource_url'] as String
    );
  }

  factory SavedItem.fromJson(Map<String, dynamic> row) {
    final key = keyFromJson(row);
    final parent = row[key.source.name] as Map<String, dynamic>;
    final post = switch (key.source) {
      SavedSource.campus => CampusPostModel.fromJson(parent),
      SavedSource.group => GroupPostModel.fromJson(parent),
      SavedSource.lost => lf.PostModel.fromDatabaseJson(parent),
    };
    return SavedItem._(
        key,
        post,
        DateTime.parse(row['saved_at'] as String).toLocal(),
        row['id'] as String?);
  }

  String get sourceLabel => switch (post) {
        GroupPostModel p => switch (p.groupType) {
            GroupType.club => 'Clubs',
            GroupType.classGroup => 'Class',
            GroupType.department => 'Department',
            GroupType.tnp => 'TNP',
            GroupType.sports || GroupType.intramural => 'Sports',
            GroupType.mentor => 'My Mentor',
            GroupType.mentorYear => 'Common Feed',
          },
        CampusPostModel() => 'Campus',
        _ => 'Lost & Found',
      };
  String get postTitle => switch (post) {
        GroupPostModel p =>
          p.title?.trim().isNotEmpty == true ? p.title! : p.body,
        CampusPostModel p => p.title,
        lf.PostModel p => p.title,
        _ => '',
      };
  List<PostAttachment> get files => switch (post) {
        GroupPostModel p => p.attachments,
        CampusPostModel p => p.attachments,
        _ => const [],
      };
  List<PostLink> get links => switch (post) {
        GroupPostModel p => p.links,
        CampusPostModel p => p.links,
        _ => const [],
      };
  PostAttachment? get file => files.where((a) => a.url == key.url).firstOrNull;
  PostLink? get link => links.where((a) => a.url == key.url).firstOrNull;
  String get title => switch (key.kind) {
        SavedKind.post => postTitle,
        SavedKind.document => file?.name ?? 'Document',
        SavedKind.link => link?.displayTitle ?? 'Link',
      };
  bool matches(String query) {
    final body = switch (post) {
      GroupPostModel p => p.body,
      CampusPostModel p => p.body,
      lf.PostModel p => p.description,
      _ => '',
    };
    final terms = [
      title,
      sourceLabel,
      postTitle,
      body,
      if (key.kind == SavedKind.post) ...[
        ...files.map((a) => a.name),
        ...links.map((l) => l.displayTitle),
      ],
      if (key.kind == SavedKind.link) key.url
    ];
    final text = terms.join(' ').toLowerCase();
    return query
        .toLowerCase()
        .trim()
        .split(RegExp(r'\s+'))
        .every(text.contains);
  }
}

class SavedRepository {
  SavedRepository(this.client, this.userId);
  final SupabaseClient client;
  final String userId;
  static const columns =
      'id,campus_id,group_id,lost_id,kind,resource_url,saved_at';
  static const details =
      '$columns,campus:posts(*),group:group_posts(*),lost:lost_found_posts(*)';

  Future<List<Map<String, dynamic>>> rows({bool includePosts = false}) async {
    final result = <Map<String, dynamic>>[];
    const size = 200;
    while (true) {
      final page = await client
          .from('saved_items')
          .select(includePosts ? details : columns)
          .eq('user_id', userId)
          .order('saved_at', ascending: false)
          .order('id')
          .range(result.length, result.length + size - 1);
      result.addAll(page);
      if (page.length < size) return result;
    }
  }

  Future<SavedItem?> resolve(String rowId) async {
    final row = await client
        .from('saved_items')
        .select(details)
        .eq('user_id', userId)
        .eq('id', rowId)
        .maybeSingle();
    return row == null ? null : SavedItem.fromJson(row);
  }

  Future<void> save(SavedKey key) async {
    try {
      await client.from('saved_items').insert({
        key.source.column: key.id,
        'kind': key.kind.name,
        'resource_url': key.url,
      });
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
    }
  }

  Future<void> remove(String rowId) async {
    await client
        .from('saved_items')
        .delete()
        .eq('user_id', userId)
        .eq('id', rowId);
  }
}

final savedRepositoryProvider = Provider<SavedRepository?>((ref) {
  if (ref.watch(devModeProvider)) return null;
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return SavedRepository(ref.watch(supabaseClientProvider), user.id);
});

final devSavedProvider = StateProvider<Map<SavedKey, SavedItem>>((ref) {
  ref.watch(devModeProvider);
  return {};
});

// Feed cards share a lightweight index. Load full content only on the Saved screen.
final savedKeysProvider =
    FutureProvider.autoDispose<Map<SavedKey, String>>((ref) async {
  final repo = ref.watch(savedRepositoryProvider);
  if (repo == null) {
    return {for (final key in ref.watch(devSavedProvider).keys) key: key.id};
  }
  return {
    for (final row in await repo.rows())
      SavedItem.keyFromJson(row): row['id'] as String
  };
});

final savedItemsProvider =
    FutureProvider.autoDispose<List<SavedItem>>((ref) async {
  final repo = ref.watch(savedRepositoryProvider);
  if (repo == null) return ref.watch(devSavedProvider).values.toList();
  return (await repo.rows(includePosts: true)).map(SavedItem.fromJson).toList();
});

Future<void> changeSaved(
    ProviderContainer scope, SavedItem item, bool save) async {
  if (scope.read(devModeProvider)) {
    scope.read(devSavedProvider.notifier).update((old) {
      final items = Map.of(old);
      if (save) {
        items[item.key] = item;
      } else {
        items.remove(item.key);
      }
      return items;
    });
    return;
  }
  final repo = scope.read(savedRepositoryProvider);
  if (repo == null) throw StateError('Please sign in.');
  if (save) {
    await repo.save(item.key);
  } else {
    final id =
        item.rowId ?? scope.read(savedKeysProvider).valueOrNull?[item.key];
    if (id == null) throw StateError('Missing saved item');
    await repo.remove(id);
  }
  scope.invalidate(savedKeysProvider);
  scope.invalidate(savedItemsProvider);
}
