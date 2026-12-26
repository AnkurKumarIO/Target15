import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';

final _metrics = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  ref.watch(currentUserProvider);
  return await ref
      .watch(supabaseClientProvider)
      .rpc<Map<String, dynamic>>('launch_health');
});

class AdminHealthTab extends ConsumerWidget {
  const AdminHealthTab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_metrics);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        const Expanded(
            child: Text('System health', style: AppTextStyles.sectionTitle)),
        IconButton(
            tooltip: 'Refresh system health',
            onPressed: () => ref.invalidate(_metrics),
            icon: const Icon(Icons.refresh))
      ]),
      if (data.isLoading) const LinearProgressIndicator(),
      data.when(
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const Text(
              'Metrics unavailable. Check admin access and refresh.'),
          data: (m) {
            String size(String key) =>
                '${((m[key] as num) / 1048576).toStringAsFixed(1)} MiB';
            return Column(children: [
              for (final row in [
                ('Registered profiles', '${m['profiles']}'),
                ('Database size', size('db_bytes')),
                ('Stored files', size('files_bytes')),
                ('Expired PDFs in next batch', '${m['expired_batch']}'),
                ('Push jobs waiting', '${m['queued']}'),
                ('Failed or exhausted jobs', '${m['failed']}'),
                ('Error reports in 24 hourly windows', '${m['errors']}'),
              ])
                Card(
                    child: ListTile(
                        title: Text(row.$1),
                        trailing: Text(row.$2,
                            style: Theme.of(context).textTheme.titleMedium))),
              const SizedBox(height: 12),
              const Text(
                  'Error reports are sampled from signed-in release builds. Check Supabase for billing and network usage.')
            ]);
          })
    ]);
  }
}
