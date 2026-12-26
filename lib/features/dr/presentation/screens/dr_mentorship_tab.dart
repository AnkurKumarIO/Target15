import 'package:college_buddy/core/widgets/app_search_field.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/mentor/data/mentor_providers.dart';
import 'package:college_buddy/features/mentor/data/mentor_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/dr_repository.dart';

typedef _Row = Map<String, dynamic>;

final departmentRosterProvider =
    FutureProvider.autoDispose.family<_Row?, String>((ref, department) {
  ref.watch(currentUserProvider);
  return ref.watch(mentorRepositoryProvider).departmentMentorship(department);
});

class DrMentorshipTab extends ConsumerStatefulWidget {
  const DrMentorshipTab({super.key, required this.scope});
  final DrScopeInfo scope;
  @override
  ConsumerState<DrMentorshipTab> createState() => _DrMentorshipTabState();
}

class _DrMentorshipTabState extends ConsumerState<DrMentorshipTab> {
  int year = 1;
  String search = '';
  bool busy = false;
  bool vacanciesOnly = false;
  String get department => widget.scope.departmentId;

  Future<void> change(String action, {String? target, String? student}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await ref.read(mentorRepositoryProvider).departmentMentorship(department,
          action: action, year: year, target: target, student: student);
      if (!mounted) return;
      ref.invalidate(studentMentorsProvider);
      ref.invalidate(myMenteesProvider);
      ref.invalidate(myAssignedMentorsProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Could not save. Check your permissions and try again.')));
      }
    } finally {
      if (mounted) {
        ref.invalidate(departmentRosterProvider(department));
        setState(() => busy = false);
      }
    }
  }

  Future<void> confirm(String title, String message, String action,
      {String? target}) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) =>
            AlertDialog(title: Text(title), content: Text(message), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(action == 'remove' ? 'Remove' : 'Distribute')),
            ]));
    if (ok == true && mounted) await change(action, target: target);
  }

  bool matches(_Row person, String query) =>
      '${person['name']} ${person['roll']}'
          .toLowerCase()
          .contains(query.trim().toLowerCase());

  Future<void> pick(List<_Row> choices, {_Row? student}) async {
    var filter = '';
    final id = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => StatefulBuilder(builder: (context, update) {
              final visible = choices.where((p) => matches(p, filter)).toList();
              return FractionallySizedBox(
                  heightFactor: 0.8,
                  child: Padding(
                      padding: EdgeInsets.fromLTRB(
                          16, 16, 16, MediaQuery.viewInsetsOf(context).bottom),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                student == null
                                    ? 'Appoint a year ${year + 2} mentor'
                                    : 'Choose a mentor for ${student['name']}',
                                style: Theme.of(context).textTheme.titleMedium),
                            AppSearchField(
                                hint: 'Search by name or roll number',
                                onChanged: (v) => update(() => filter = v)),
                            if (visible.isEmpty)
                              const ListTile(
                                  title: Text('No eligible mentors found')),
                            Expanded(
                                child: ListView.builder(
                                    itemCount: visible.length,
                                    itemBuilder: (context, i) {
                                      final p = visible[i];
                                      return ListTile(
                                          title: Text(p['name'] as String? ??
                                              'Unnamed'),
                                          subtitle:
                                              Text(p['roll'] as String? ?? ''),
                                          trailing: student == null
                                              ? const Text('Appoint')
                                              : Text(
                                                  student['mentor'] == p['id']
                                                      ? 'Current'
                                                      : 'Assign'),
                                          onTap: () =>
                                              Navigator.pop(context, p['id']));
                                    })),
                          ])));
            }));
    if (id != null && mounted) {
      await change(student == null ? 'appoint' : 'assign',
          target: id, student: student?['id'] as String?);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = departmentRosterProvider(department);
    return ref.watch(provider).when(
        loading: () => const LoadingView(),
        error: (_, __) => ErrorView(
            message: 'Could not load mentorship.',
            onRetry: () => ref.invalidate(provider)),
        data: (data) {
          if (data == null) {
            return Center(
                child: TextButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: const Text('DR delegation required · Check again'),
                    onPressed: () => ref.invalidate(provider)));
          }
          final people = List<_Row>.from(data['people'] as List? ?? []);
          final adrs = List<_Row>.from(data['adrs'] as List? ?? []);
          final seniors = people.where((p) => p['year'] == year + 2);
          final mentors = seniors.where((p) => p['appointed'] == true).toList();
          final students = people.where((p) => p['year'] == year).toList();
          final loads = <String, int>{};
          for (final p in students) {
            final id = p['mentor'] as String?;
            if (id != null) loads[id] = (loads[id] ?? 0) + 1;
          }
          final names = {for (final m in mentors) m['id']: m['name']};
          final vacancies = students
              .where((p) => p['mentor'] == null && p['pending'] != true)
              .length;
          final pending = students.where((p) => p['pending'] == true).length;
          final visible = students
              .where((p) =>
                  (!vacanciesOnly || p['mentor'] == null) &&
                  (matches(p, search) ||
                      (names[p['mentor']] ?? '')
                          .toString()
                          .toLowerCase()
                          .contains(search.trim().toLowerCase())))
              .toList();
          return AbsorbPointer(
              absorbing: busy,
              child: RefreshIndicator(
                  onRefresh: () async => ref.invalidate(provider),
                  child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                            padding: const EdgeInsets.all(16),
                            sliver: SliverList.list(children: [
                              Text('${widget.scope.departmentCode} mentorship',
                                  style:
                                      Theme.of(context).textTheme.titleLarge),
                              if (widget.scope.post == 'dr' && adrs.isNotEmpty)
                                ExpansionTile(
                                    tilePadding: EdgeInsets.zero,
                                    title: const Text('ADR permissions'),
                                    children: [
                                      for (final adr in adrs)
                                        SwitchListTile(
                                            title: Text(
                                                adr['name'] as String? ??
                                                    'ADR'),
                                            subtitle:
                                                const Text('Manage mentorship'),
                                            value: adr['delegated'] == true,
                                            onChanged: (v) => change(
                                                v ? 'delegate' : 'revoke',
                                                target: adr['id'] as String))
                                    ]),
                              const SizedBox(height: 12),
                              SegmentedButton<int>(
                                  segments: const [
                                    ButtonSegment(
                                        value: 1, label: Text('First year')),
                                    ButtonSegment(
                                        value: 2, label: Text('Second year'))
                                  ],
                                  selected: {
                                    year
                                  },
                                  onSelectionChanged: (v) => setState(() {
                                        year = v.first;
                                        search = '';
                                        vacanciesOnly = false;
                                      })),
                              const SizedBox(height: 16),
                              Text(
                                  'Students ${students.length} · Mentors ${mentors.length} · Unassigned $vacancies'),
                              if (pending > 0)
                                Text('$pending awaiting year rollover'),
                              if (busy) const LinearProgressIndicator(),
                              const SizedBox(height: 12),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                OutlinedButton(
                                    onPressed: () => pick(seniors
                                        .where((p) => p['appointed'] != true)
                                        .toList()),
                                    child: const Text('Appoint mentor')),
                                FilledButton(
                                    onPressed: mentors.isEmpty || vacancies == 0
                                        ? null
                                        : () => confirm(
                                            'Distribute students?',
                                            'Assign $vacancies students to the least-loaded mentors. Existing pairs will stay together.',
                                            'distribute'),
                                    child: const Text('Distribute')),
                              ]),
                              if (mentors.isEmpty)
                                Text(
                                    'Appoint year ${year + 2} mentors before distributing students.'),
                              if (mentors.isNotEmpty)
                                ExpansionTile(
                                  key: PageStorageKey((department, year)),
                                  tilePadding: EdgeInsets.zero,
                                  title: const Text('Appointed mentors'),
                                  children: [
                                    for (final m in mentors)
                                      ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(m['name'] as String? ??
                                              'Unnamed'),
                                          subtitle: Text(
                                              "${m['roll']} · ${loads[m['id']] ?? 0} mentees"),
                                          trailing: IconButton(
                                              tooltip: 'Remove mentor',
                                              icon: const Icon(
                                                  Icons.person_remove_outlined),
                                              onPressed: () => confirm(
                                                  "Remove ${m['name']}?",
                                                  mentors.length == 1
                                                      ? 'Students will be unassigned until you appoint a replacement and distribute them.'
                                                      : 'Unassigned students and this mentor’s group will be distributed among remaining mentors.',
                                                  'remove',
                                                  target: m['id'] as String))),
                                  ],
                                ),
                              const SizedBox(height: 8),
                              AppSearchField(
                                  key: ValueKey(year),
                                  hint: 'Student, roll number or mentor',
                                  onChanged: (s) => setState(() => search = s)),
                              Align(
                                  alignment: Alignment.centerLeft,
                                  child: FilterChip(
                                      label: const Text('Without a mentor'),
                                      selected: vacanciesOnly,
                                      onSelected: (v) =>
                                          setState(() => vacanciesOnly = v))),
                              if (visible.isEmpty)
                                const Text('No students to show'),
                            ])),
                        SliverList.builder(
                            itemCount: visible.length,
                            itemBuilder: (context, i) {
                              final p = visible[i];
                              return ListTile(
                                  title:
                                      Text(p['name'] as String? ?? 'Unnamed'),
                                  subtitle: Text(
                                      "${p['roll']} · ${names[p['mentor']] ?? (p['pending'] == true ? 'Awaiting promotion' : 'Unassigned')}"),
                                  trailing: TextButton(
                                      onPressed: mentors.isEmpty
                                          ? null
                                          : () => pick(mentors, student: p),
                                      child: Text(p['mentor'] == null
                                          ? 'Assign'
                                          : 'Change')));
                            }),
                      ])));
        });
  }
}
