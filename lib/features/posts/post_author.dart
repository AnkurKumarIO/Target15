import 'package:flutter/material.dart';

class PostAuthor extends StatelessWidget {
  const PostAuthor(
      {super.key,
      required this.name,
      required this.role,
      this.scope,
      this.createdAt});

  final String? name;
  final String? role;
  final String? scope;
  final DateTime? createdAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final color = switch (role) {
      'CR' || 'ACR' => dark ? Colors.blue.shade200 : Colors.blue.shade900,
      'DR' ||
      'ADR' ||
      'Council Member' =>
        dark ? Colors.purple.shade200 : Colors.purple.shade800,
      'Club Head' ||
      'Core Member' ||
      'Club Member' =>
        dark ? Colors.teal.shade200 : Colors.teal.shade800,
      'Admin' => dark ? Colors.amber.shade200 : Colors.brown.shade700,
      'Student' => theme.colorScheme.onSurfaceVariant,
      _ => theme.colorScheme.primary,
    };
    final date = createdAt?.toLocal();
    final local = MaterialLocalizations.of(context);
    final details = [
      if (scope?.isNotEmpty == true) scope!,
      if (date != null) local.formatShortDate(date),
      if (date != null)
        local.formatTimeOfDay(TimeOfDay.fromDateTime(date),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
  }
}
