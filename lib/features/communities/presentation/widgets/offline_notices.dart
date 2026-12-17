import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/academic_cache.dart';

typedef _Query = ({String uid, String channel, String? scope});
final _saved = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, _Query>(
        (ref, q) => AcademicCache.recover(q.uid, q.channel, q.scope));

class OfflineNotices extends ConsumerWidget {
  const OfflineNotices(
      {super.key,
      required this.uid,
      this.classId,
      this.departmentId,
      required this.retry});
  final String uid;
  final String? classId;
  final String? departmentId;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Material(
        child: SafeArea(
            child: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Saved notices', style: text.headlineSmall),
      const SizedBox(height: 8),
      const Text(
          'Offline · Read only. Notices are saved for 24 hours when you open each tab online.'),
      Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: retry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'))),
      for (final entry in const {
        'class': 'Class',
        'department': 'Department',
        'tnp': 'TNP'
      }.entries) ...[
        const Divider(),
        Text(entry.value, style: text.titleMedium),
        ref
            .watch(_saved((
              uid: uid,
              channel: entry.key,
              scope: entry.key == 'class' ? classId : departmentId
            )))
            .when(
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => const Text('Couldn’t open saved notices.'),
                data: (rows) => rows.isEmpty
                    ? const Text('No recent notices saved.')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            for (final row in rows) ...[
                              const SizedBox(height: 12),
                              Text(row['title']?.toString() ?? '',
                                  style: text.titleSmall),
                              Text(row['body']?.toString() ?? ''),
                            ]
                          ])),
        const SizedBox(height: 12),
      ]
    ])));
  }
}
