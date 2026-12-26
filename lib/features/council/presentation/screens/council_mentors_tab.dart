import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/mentor/data/mentor_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class CouncilMentorsTab extends ConsumerWidget {
  const CouncilMentorsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(studentMentorsProvider).when(
          loading: () => const LoadingView(),
          error: (_, __) => ErrorView(
            message: 'Could not load the mentor directory.',
            onRetry: () => ref.invalidate(studentMentorsProvider),
          ),
          data: (names) {
            final groups = <String, List<String>>{};
            int alphabetical(String a, String b) =>
                a.toLowerCase().compareTo(b.toLowerCase());
            for (final entry in names) {
              final code = entry.department.trim().toUpperCase();
              (groups[code] ??= []).add(entry.name.trim());
            }
            final departments = groups.keys.toList()..sort(alphabetical);
            for (final names in groups.values) {
              names.sort(alphabetical);
            }
            return RefreshIndicator(
              onRefresh: () => ref.refresh(studentMentorsProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Student Mentors',
                      style: Theme.of(context).textTheme.titleLarge),
                  if (names.isEmpty)
                    const ListTile(title: Text('No mentors appointed yet')),
                  const SizedBox(height: 12),
                  for (final department in departments)
                    Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(department,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary)),
                            const Divider(height: 20),
                            for (final name in groups[department]!)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Text(name,
                                    style:
                                        Theme.of(context).textTheme.bodyLarge),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
  }
}
