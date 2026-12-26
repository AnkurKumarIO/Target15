import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/data/profile_repository.dart';
import 'package:college_buddy/features/adoption/presentation/adoption_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/cr_providers.dart';

class CrSectionsScreen extends ConsumerStatefulWidget {
  const CrSectionsScreen({super.key});
  @override
  ConsumerState<CrSectionsScreen> createState() => _CrSectionsScreenState();
}

class _CrSectionsScreenState extends ConsumerState<CrSectionsScreen> {
  bool busy = false;

  Future<void> decide(Map<String, dynamic> row, bool approve) async {
    final action = approve ? 'Approve' : 'Reject';
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text('$action section change?'),
                content: Text(
                    "${row['name']} (${row['roll']}) requested a move from section ${row['from']} to ${row['to']}."),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(action)),
                ]));
    if (ok != true || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await ref.read(profileRepositoryProvider).decideSection(
          row['id'] as String, approve ? 'approved' : 'rejected');
      if (!mounted) return;
      ref.invalidate(crYearStudentsProvider);
      ref.invalidate(allClassesSummaryProvider);
      ref.invalidate(classRosterProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(approve ? 'Section updated.' : 'Request rejected.')));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Could not process the request. Check the refreshed list.')));
      }
    } finally {
      if (mounted) {
        ref.invalidate(crSectionInboxProvider);
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(canManageSectionsProvider)) {
      return const Scaffold(body: Center(child: Text('CR access required.')));
    }
    scheduleMarkRoutesRead(context, ref,
        shouldMark: ref.watch(crSectionInboxProvider).hasValue,
        routes: const ['/cr/sections']);
    final style = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
        appBar: AppBar(title: const Text('Sections'), actions: [
          IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh),
              onPressed: () => ref.invalidate(crSectionInboxProvider))
        ]),
        body: ref.watch(crSectionInboxProvider).when(
            loading: () => const LoadingView(),
            error: (_, __) => ErrorView(
                message: 'Could not load sections.',
                onRetry: () => ref.invalidate(crSectionInboxProvider)),
            data: (inbox) => RefreshIndicator(
                onRefresh: () => ref.refresh(crSectionInboxProvider.future),
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text('Correction requests (${inbox.requests.length})',
                          style: style),
                      const Text(
                          'Verify the student belongs in your section before approving.'),
                      if (busy) const LinearProgressIndicator(),
                      if (inbox.requests.isEmpty)
                        const ListTile(title: Text('No pending requests')),
                      for (final row in inbox.requests)
                        Card(
                            child: Column(children: [
                          ListTile(
                              title: Text("${row['name']} · ${row['roll']}"),
                              subtitle: Text(
                                  "${row['department']} · Year ${row['year']} · Section ${row['from']} → ${row['to']}")),
                          OverflowBar(
                              alignment: MainAxisAlignment.end,
                              spacing: 8,
                              children: [
                                TextButton(
                                    onPressed:
                                        busy ? null : () => decide(row, false),
                                    child: const Text('Reject')),
                                FilledButton(
                                    onPressed:
                                        busy ? null : () => decide(row, true),
                                    child: const Text('Approve')),
                              ]),
                        ])),
                      const SizedBox(height: 20),
                      Text('Missing sections (${inbox.missing.length})',
                          style: style),
                      const Text(
                          'Students in your department and year who still need to select a section.'),
                      if (inbox.missing.isEmpty)
                        const ListTile(title: Text('No missing sections')),
                      for (final row in inbox.missing)
                        ListTile(
                            title: Text("${row['name']} · ${row['roll']}"),
                            subtitle: Text(
                                "${row['department']} · Year ${row['year']}")),
                    ]))));
  }
}
