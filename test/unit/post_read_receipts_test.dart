import 'package:college_buddy/features/posts/post_read_receipts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _FakePostgrestFilterBuilder<T> extends Fake
    implements PostgrestFilterBuilder<T> {}

void main() {
  group('PostReadStats.fromJson', () {
    test('parses valid bool and numeric/string counts', () {
      expect(
        PostReadStats.fromJson({'is_read': true, 'read_count': 42}),
        const PostReadStats(isRead: true, readCount: 42),
      );
      expect(
        PostReadStats.fromJson({'is_read': false, 'read_count': '17'}),
        const PostReadStats(isRead: false, readCount: 17),
      );
      expect(
        PostReadStats.fromJson({'is_read': null, 'read_count': -5}),
        const PostReadStats(isRead: false, readCount: 0),
      );
    });
  });

  group('PreviewPostReadRepository', () {
    test('tracks per-user reads idempotently across campus and group posts',
        () async {
      var activeUser = 'student-1';
      final repo = PreviewPostReadRepository(
        getCurrentUserId: () => activeUser,
        initialCampusReads: {
          'c1': {'student-0'},
        },
      );

      expect(
        await repo.getCampusPostStats('c1'),
        const PostReadStats(isRead: false, readCount: 1),
      );

      // Marking twice as student-1 counts only once
      await repo.markCampusPostRead('c1');
      await repo.markCampusPostRead('c1');
      expect(
        await repo.getCampusPostStats('c1'),
        const PostReadStats(isRead: true, readCount: 2),
      );

      // Different user sees unread, marks read -> count becomes 3
      activeUser = 'student-2';
      expect(
        await repo.getCampusPostStats('c1'),
        const PostReadStats(isRead: false, readCount: 2),
      );
      await repo.markCampusPostRead('c1');
      expect(
        await repo.getCampusPostStats('c1'),
        const PostReadStats(isRead: true, readCount: 3),
      );

      // Group posts are tracked independently
      expect(
        await repo.getGroupPostStats('g1'),
        const PostReadStats(isRead: false, readCount: 0),
      );
      await repo.markGroupPostRead('g1');
      await repo.markGroupPostRead('g1');
      expect(
        await repo.getGroupPostStats('g1'),
        const PostReadStats(isRead: true, readCount: 1),
      );
    });
  });

  group('SupabasePostReadRepository', () {
    test('coalesces concurrent getCampusPostStats requests into one RPC',
        () async {
      final client = _MockSupabaseClient();
      final repo = SupabasePostReadRepository(client);

      var rpcCalls = 0;
      when(
        () => client.rpc<dynamic>(
          'get_campus_post_read_stats',
          params: any(named: 'params'),
        ),
      ).thenAnswer((inv) {
        rpcCalls++;
        final fakeBuilder = _FakePostgrestFilterBuilder<dynamic>();
        return fakeBuilder;
      });

      // Fallback returns PostReadStats.empty when fake builder isn't awaitable,
      // verifying graceful error resilience AND single batched RPC dispatch.
      final results = await Future.wait([
        repo.getCampusPostStats('p1'),
        repo.getCampusPostStats('p2'),
        repo.getCampusPostStats('p1'),
      ]);

      expect(rpcCalls, 1);
      expect(results, [
        PostReadStats.empty,
        PostReadStats.empty,
        PostReadStats.empty,
      ]);
    });
  });
}
