import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_error_handler.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../about/team_credits.dart';
import '../../../roles/presentation/role_provider.dart';
import '../widgets/admin_confirm_dialog.dart';

final _canManage = Provider<bool>((ref) =>
    ref.watch(effectiveUserRolesProvider).asData?.value.isAdmin == true &&
    !ref.watch(studentViewModeProvider));

void _refresh(WidgetRef ref) {
  ref.invalidate(savedCreditsProvider);
  ref.invalidate(teamCreditsProvider);
}

class AdminTeamTab extends ConsumerWidget {
  const AdminTeamTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(_canManage)) {
      return const Center(child: Text('Admin access required.'));
    }
    final credits = ref.watch(teamCreditsProvider);
    return credits.when(
      skipLoadingOnRefresh: false,
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
          message: AppErrorHandler.message(e, 'We couldn’t load team credits.'),
          onRetry: () => _refresh(ref)),
      data: (items) => RefreshIndicator(
        onRefresh: () async {
          _refresh(ref);
          await ref
              .read(teamCreditsProvider.future)
              .then<void>((_) {}, onError: (Object _) {});
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
          children: [
            const Text('Development Team', style: AppTextStyles.sectionTitle),
            const SizedBox(height: 8),
            const Text(
                'Credits appear in About College Buddy, including before sign-in. Only publish details with permission. These credits do not change account roles.'),
            const SizedBox(height: 16),
            FilledButton.icon(
                icon: const Icon(Icons.person_add_alt_outlined),
                label: const Text('Add credit'),
                onPressed: () => _edit(context, null)),
            for (final section in CreditSection.values) ...[
              Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 8),
                  child: Text(section.title,
                      style: Theme.of(context).textTheme.titleMedium)),
              if (!items.any((e) => e.section == section))
                const Text('No credits yet.'),
              for (final item in items.where((e) => e.section == section))
                Card(
                    child: ListTile(
                  leading: Text('${item.order}'),
                  title: Text(item.name),
                  subtitle: item.contribution.isEmpty
                      ? null
                      : Text(item.contribution),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _edit(context, item),
                )),
            ]
          ],
        ),
      ),
    );
  }

  void _edit(BuildContext context, TeamCredit? item) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        fullscreenDialog: true, builder: (_) => _CreditEditor(item)));
  }
}

class _CreditEditor extends ConsumerStatefulWidget {
  const _CreditEditor(this.item);
  final TeamCredit? item;

  @override
  ConsumerState<_CreditEditor> createState() => _CreditEditorState();
}

class _CreditEditorState extends ConsumerState<_CreditEditor> {
  final _form = GlobalKey<FormState>();
  late CreditSection _section =
      widget.item?.section ?? CreditSection.development;
  late String _name, _contribution, _github, _linkedin;
  late int _order;
  bool _busy = false;
  String? _error;

  Future<void> _remove() async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Remove credit?'),
                content: Text(
                    'Remove ${widget.item!.name} from the public Development Team page?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Remove')),
                ]));
    if (confirmed == true && mounted) await _submit(remove: true);
  }

  Future<void> _submit({bool remove = false}) async {
    if (_busy || !ref.read(_canManage)) return;
    if (!remove) {
      if (!_form.currentState!.validate()) return;
      _form.currentState!.save();
      final confirmed = await confirmAdminAction(
        context,
        title: widget.item == null
            ? 'Confirm Add Credit'
            : 'Confirm Update Credit',
        message: widget.item == null
            ? 'Publish "$_name" to the public Development Team page?'
            : 'Save changes for "$_name" on the public Development Team page?',
        confirmLabel: 'Confirm',
      );
      if (!confirmed || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(teamRepositoryProvider);
      if (remove) {
        await repo.remove(widget.item!.id!);
      } else {
        await repo.save(TeamCredit(
            id: widget.item?.id,
            name: _name,
            section: _section,
            contribution: _contribution,
            order: _order,
            github: _github,
            linkedin: _linkedin));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppErrorHandler.message(error,
            'We couldn’t confirm this change. Refresh the team list before trying again.',
            submission: true);
      });
      return;
    }
    if (!mounted) return;
    _refresh(ref);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar:
            AppBar(title: Text(item == null ? 'Add credit' : 'Edit credit')),
        body: !ref.watch(_canManage)
            ? const Center(child: Text('Admin access required.'))
            : SafeArea(
                child: AbsorbPointer(
                    absorbing: _busy,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                          key: _form,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                    'All fields are public. Saving publishes changes immediately.'),
                                const SizedBox(height: 20),
                                DropdownButtonFormField<CreditSection>(
                                    initialValue: _section,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                        labelText: 'Section'),
                                    items: [
                                      for (final section
                                          in CreditSection.values)
                                        DropdownMenuItem(
                                            value: section,
                                            child: Text(section.title))
                                    ],
                                    onChanged: (value) {
                                      if (value != null) _section = value;
                                    }),
                                const SizedBox(height: 18),
                                TextFormField(
                                    initialValue: item?.name,
                                    maxLength: 80,
                                    decoration: const InputDecoration(
                                        labelText: 'Display name'),
                                    validator: (v) => v!.trim().isEmpty
                                        ? 'Enter a name.'
                                        : null,
                                    onSaved: (v) => _name = v!.trim()),
                                TextFormField(
                                    initialValue: item?.contribution,
                                    maxLength: 160,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                        labelText:
                                            'Role or contribution (optional)'),
                                    onSaved: (v) => _contribution = v!.trim()),
                                TextFormField(
                                    initialValue: item?.github,
                                    decoration: const InputDecoration(
                                        labelText: 'GitHub username (optional)',
                                        hintText: 'username'),
                                    validator: (v) =>
                                        RegExp(r'^[a-zA-Z0-9-]{0,39}$')
                                                .hasMatch(v!.trim())
                                            ? null
                                            : 'Enter just the GitHub username.',
                                    onSaved: (v) => _github = v!.trim()),
                                const SizedBox(height: 18),
                                TextFormField(
                                    initialValue: item?.linkedin,
                                    decoration: const InputDecoration(
                                        labelText:
                                            'LinkedIn profile ID (optional)',
                                        helperText:
                                            'Enter the part after linkedin.com/in/'),
                                    validator: (v) => RegExp(
                                                r'^[a-zA-Z0-9_-]{0,100}$')
                                            .hasMatch(v!.trim())
                                        ? null
                                        : 'Enter just the LinkedIn profile ID.',
                                    onSaved: (v) => _linkedin = v!.trim()),
                                const SizedBox(height: 18),
                                TextFormField(
                                    initialValue: '${item?.order ?? 0}',
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                        labelText: 'Display order',
                                        helperText:
                                            'Lower numbers appear first in each section.'),
                                    validator: (v) => RegExp(r'^[0-9]{1,4}$')
                                            .hasMatch(v!.trim())
                                        ? null
                                        : 'Choose a number from 0 to 9999.',
                                    onSaved: (v) =>
                                        _order = int.parse(v!.trim())),
                                const SizedBox(height: 18),
                                if (_error != null)
                                  Semantics(
                                      liveRegion: true,
                                      child: Text(_error!,
                                          style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error))),
                                FilledButton(
                                    onPressed: _busy ? null : () => _submit(),
                                    child: Text(
                                        _busy ? 'Updating…' : 'Save credit')),
                                if (item != null)
                                  TextButton(
                                      onPressed: _busy ? null : _remove,
                                      child: Text('Remove credit',
                                          style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error))),
                              ])),
                    ))),
      ),
    );
  }
}
