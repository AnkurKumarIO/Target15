import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/posts/post_deletion.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import '../../domain/group_post_model.dart';
import '../../domain/post_schedule_formatter.dart';
import '../screens/group_post_detail_screen.dart';

typedef _Entry = ({
  GroupPostModel post,
  String title,
  String time,
  String? venue
});

int _minutes(String time) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)?', caseSensitive: false)
      .firstMatch(time.trim());
  if (m == null) return 1440;
  var h = int.parse(m[1]!);
  if (m[3] != null) h = h % 12 + (m[3]!.toUpperCase() == 'PM' ? 12 : 0);
  return h * 60 + int.parse(m[2]!);
}

class ClassSchedule extends StatefulWidget {
  const ClassSchedule({super.key, required this.posts, required this.cohort});
  final List<GroupPostModel> posts;
  final String cohort;
  @override
  State<ClassSchedule> createState() => _ClassScheduleState();
}

class _ClassScheduleState extends State<ClassSchedule>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  DateTime selected = DateUtils.dateOnly(DateTime.now());
  final days = <String, List<_Entry>>{};
  @override
  void initState() {
    super.initState();
    _index();
  }

  @override
  void didUpdateWidget(ClassSchedule oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.posts != widget.posts) _index();
  }

  void _index() {
    days.clear();
    for (final post in widget.posts) {
      final data = PostScheduleFormatter.parseBody(post.body);
      if (data.dateLabel == null) continue;
      final entries = days.putIfAbsent(data.dateLabel!, () => []);
      if (data.slots.isEmpty) {
        entries.add((
          post: post,
          title: post.title ?? data.category ?? 'Class notice',
          time: data.timeLabel ?? 'Time TBA',
          venue: data.venueLabel
        ));
      } else {
        for (final slot in data.slots) {
          entries.add((
            post: post,
            title: slot.activity,
            time: slot.time,
            venue: data.venueLabel
          ));
        }
      }
    }
    for (final list in days.values) {
      list.sort((a, b) => _minutes(a.time).compareTo(_minutes(b.time)));
    }
  }

  void _select(DateTime date) => setState(() => selected = date);
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final local = MaterialLocalizations.of(context);
    final today = DateUtils.isSameDay(selected, DateTime.now());
    final dates = List.generate(
        7, (i) => DateUtils.addDaysToDate(selected, 1 - selected.weekday + i));
    final entries =
        days[PostScheduleFormatter.formatDate(selected)] ?? const <_Entry>[];
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CampusBanner(
              child: Column(children: [
            Row(children: [
              Icon(Icons.calendar_month_outlined,
                  color: AppColors.bannerGold(Theme.of(context).brightness),
                  size: 18),
              const SizedBox(width: 8),
              Expanded(
                  child: InkWell(
                      onTap: () => _select(DateUtils.dateOnly(DateTime.now())),
                      child: Tooltip(
                          message: 'Return to today',
                          child: Text(local.formatMonthYear(selected),
                              style: AppTextStyles.titleMedium)))),
              for (final step in [-1, 1])
                IconButton(
                    tooltip: step < 0 ? 'Previous week' : 'Next week',
                    visualDensity: VisualDensity.compact,
                    color: Colors.white,
                    onPressed: () =>
                        _select(DateUtils.addDaysToDate(selected, step * 7)),
                    icon: Icon(
                        step < 0 ? Icons.chevron_left : Icons.chevron_right))
            ]),
            const SizedBox(height: 6),
            Row(children: [
              for (final date in dates)
                Expanded(child: Builder(builder: (_) {
                  final active = date == selected;
                  final key = PostScheduleFormatter.formatDate(date);
                  final dot = days.containsKey(key);
                  return Semantics(
                      selected: active,
                      button: true,
                      label: local.formatFullDate(date),
                      child: GestureDetector(
                          onTap: () => _select(date),
                          child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                  color: active
                                      ? AppColors.bannerGold(
                                          Theme.of(context).brightness)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(15)),
                              child: DefaultTextStyle.merge(
                                  style: TextStyle(
                                      color: active
                                          ? AppColors.primary
                                          : Colors.white,
                                      fontWeight: FontWeight.w700),
                                  child: Column(children: [
                                    FittedBox(
                                        child: Text(key.substring(0, 3),
                                            style:
                                                const TextStyle(fontSize: 11))),
                                    const SizedBox(height: 6),
                                    FittedBox(
                                        child: Text('${date.day}',
                                            style:
                                                const TextStyle(fontSize: 17))),
                                    const SizedBox(height: 6),
                                    Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: !dot
                                                ? Colors.transparent
                                                : active
                                                    ? AppColors.primary
                                                    : AppColors.bannerGold(
                                                        Theme.of(context)
                                                            .brightness)))
                                  ])))));
                }))
            ])
          ])),
          const SizedBox(height: 20),
          SizedBox(
              width: double.infinity,
              child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    SectionTitle(today
                        ? 'Today’s schedule'
                        : local.formatShortDate(selected)),
                    Text(widget.cohort,
                        style: Theme.of(context).textTheme.bodySmall)
                  ])),
          const SizedBox(height: 10),
          Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (entries.isEmpty)
                      const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                              'No class activities scheduled for this day.')),
                    for (final entry in entries) ...[
                      if (entry != entries.first)
                        const Divider(height: 1, indent: 94, endIndent: 16),
                      _ScheduleRow(entry)
                    ]
                  ])),
          const SizedBox(height: 20),
          const SectionTitle('Class notices')
        ]));
  }
}

class _ScheduleRow extends ConsumerWidget {
  const _ScheduleRow(this.entry);
  final _Entry entry;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final post = entry.post;
    final canDelete = !ref.watch(studentViewModeProvider) &&
        watchCanDelete(ref, PostSource.group, post.authorId);
    final theme = Theme.of(context);
    return InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) =>
                GroupPostDetailScreen(post: post, canDelete: canDelete))),
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
            child: Row(children: [
              SizedBox(
                  width: 76,
                  child: Text(entry.time.replaceFirst(' - ', '\n'),
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          height: 1.65))),
              Icon(Icons.radio_button_checked,
                  size: 13,
                  color: theme.brightness == Brightness.dark
                      ? AppColors.primaryLight
                      : AppColors.antiqueGold),
              const SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(entry.title, style: AppTextStyles.titleSmall),
                    if (entry.venue != null)
                      Text(entry.venue!, style: theme.textTheme.bodySmall)
                  ])),
              const Icon(Icons.chevron_right, size: 18)
            ])));
  }
}
