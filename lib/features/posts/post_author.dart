import 'package:college_buddy/core/constants/campus_accent.dart';
import 'package:material_ui/material_ui.dart';

class PostAuthor extends StatelessWidget {
  const PostAuthor(
      {super.key,
      required this.name,
      required this.role,
      this.scope,
      this.showAvatar = false,
      this.createdAt});

  final bool showAvatar;
  final String? name;
  final String? role;
  final String? scope;
  final DateTime? createdAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final color = role == 'Student' || role == null
        ? theme.colorScheme.onSurfaceVariant
        : CampusAccent.forRole(role).ink(theme.brightness);
    final date = createdAt?.toLocal();
    final local = MaterialLocalizations.of(context);
    final details = [
      if (scope?.isNotEmpty == true) scope!,
      if (date != null) local.formatShortDate(date),
      if (date != null)
        local.formatTimeOfDay(TimeOfDay.fromDateTime(date),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context)),
    ];
    final attribution =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
                name?.trim().isNotEmpty == true
                    ? name!.trim()
                    : 'Name unavailable',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            if (role?.isNotEmpty == true)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: color.withValues(alpha: dark ? .16 : .09),
                    borderRadius: BorderRadius.circular(6)),
                child: Text(role!,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: color, fontWeight: FontWeight.w700)),
              ),
          ]),
      if (details.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(details.join(' · '),
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    ]);
    if (!showAvatar || name?.trim().isNotEmpty != true) return attribution;
    final initials = name!
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((word) => word.characters.first)
        .join()
        .toUpperCase();
    return Row(children: [
      CircleAvatar(
          radius: 19,
          backgroundColor: color.withValues(alpha: .12),
          child: Text(initials,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: color))),
      const SizedBox(width: 10),
      Expanded(child: attribution)
    ]);
  }
}
