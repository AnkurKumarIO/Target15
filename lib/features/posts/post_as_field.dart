import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/supabase/supabase_client.dart';
import '../auth/data/dev_auth_provider.dart';
import '../roles/presentation/role_provider.dart';

typedef PostingTarget = ({String channel, String? scope});

final postingRolesProvider = FutureProvider.autoDispose
    .family<List<String>, PostingTarget>((ref, target) async {
  if (ref.watch(devModeProvider)) {
    final preview = ref.watch(devRoleProvider);
    final label = switch (preview) {
      DevPreviewRole.cr => 'CR',
      DevPreviewRole.dr => 'DR',
      DevPreviewRole.adr => 'ADR',
      DevPreviewRole.techSecretary => 'Department · Technical Secretary',
      DevPreviewRole.tnpRep => 'T&P Representative',
      DevPreviewRole.sportsSecretary => 'Sports Secretary',
      DevPreviewRole.studentMentor => 'Student Mentor',
      DevPreviewRole.councilMember => 'Council Member',
      _ => preview.label,
    };
    if (target.channel != 'campus') return [label];
    return [
      if (preview == DevPreviewRole.admin ||
          preview == DevPreviewRole.councilMember ||
          (target.scope == null &&
              const {
                DevPreviewRole.dr,
                DevPreviewRole.adr,
                DevPreviewRole.tnpRep,
                DevPreviewRole.sportsSecretary,
                DevPreviewRole.studentMentor,
              }.contains(preview)) ||
          (target.scope != null &&
              (preview == DevPreviewRole.clubHead ||
                  preview == DevPreviewRole.clubCoreMember)))
        label,
      'Student',
    ];
  }
  final roles = await ref.watch(supabaseClientProvider).rpc<List<dynamic>>(
      'posting_roles',
      params: {'channel': target.channel, 'scope': target.scope});
  return roles.cast<String>();
});

class PostAsField extends ConsumerWidget {
  const PostAsField(
      {super.key,
      required this.target,
      required this.onSaved,
      this.onSelectionChanged,
      required this.busy});
  final PostingTarget target;
  final ValueChanged<String?> onSaved;
  final ValueChanged<String?>? onSelectionChanged;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = postingRolesProvider(target);
    final result = ref.watch(provider);
    final options = result.valueOrNull ?? const <String>[];
    if (options.isEmpty) {
      return FormField<String>(
        validator: (_) => 'Select a valid posting role.',
        builder: (_) => result.isLoading
            ? const LinearProgressIndicator()
            : TextButton(
                onPressed: () => ref.invalidate(provider),
                child: Text(result.hasError
                    ? 'Could not load posting roles. Retry'
                    : 'No posting role available. Refresh')),
      );
    }
    return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: options.length == 1
            ? FormField<String>(
                onSaved: (_) => onSaved(options.single),
                builder: (_) => Text('Posting as ${options.single}',
                    style: Theme.of(context).textTheme.labelLarge))
            : DropdownButtonFormField<String>(
                key: ValueKey((target, options.join('|'))),
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Post as', border: OutlineInputBorder()),
                initialValue: options.first,
                items: [
                  for (final label in options)
                    DropdownMenuItem(
                        value: label,
                        child: Text(label, overflow: TextOverflow.ellipsis))
                ],
                onChanged: busy
                    ? null
                    : (role) {
                        if (role != null) onSelectionChanged?.call(role);
                      },
                onSaved: onSaved,
              ));
  }
}
