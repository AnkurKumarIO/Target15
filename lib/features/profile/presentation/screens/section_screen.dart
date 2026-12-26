import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/features/auth/data/dev_auth_provider.dart';
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/profile_repository.dart';
import '../../domain/class_model.dart';
import '../../domain/profile_model.dart';
import '../profile_controller.dart';

class SectionField extends ConsumerWidget {
  const SectionField(
      {super.key,
      required this.cohort,
      required this.selected,
      required this.onChanged});
  final ClassesQueryParam cohort;
  final ClassModel? selected;
  final ValueChanged<ClassModel?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = classesListProvider(cohort);
    return ref.watch(source).when(
        loading: () => const LinearProgressIndicator(),
        error: (_, __) => InlineFailure(
            message: 'Could not load sections.',
            onRetry: () => ref.invalidate(source)),
        data: (options) {
          if (options.isEmpty) {
            return const Text(
                'No sections have been set up for your year. You can continue for now. We’ll ask you to choose when sections are available.');
          }
          final value = options.length == 1
              ? options.single
              : options.contains(selected)
                  ? selected
                  : null;
          return DropdownButtonFormField<ClassModel>(
            key: ValueKey((cohort, value?.id)),
            initialValue: value,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Class / Section',
                hintText: 'Choose your section',
                prefixIcon: Icon(Icons.groups_outlined)),
            items: [
              for (final option in options)
                DropdownMenuItem(
                    value: option, child: Text('Section ${option.section}'))
            ],
            onChanged: onChanged,
            validator: (v) => v == null ? 'Please select your section' : null,
          );
        });
  }
}

/// Presented by the router only for returning students without a valid section.
class SectionScreen extends ConsumerStatefulWidget {
  const SectionScreen({super.key});
  @override
  ConsumerState<SectionScreen> createState() => _SectionScreenState();
}

class _SectionScreenState extends ConsumerState<SectionScreen> {
  ClassModel? selected;
  bool saving = false;

  Future<void> save(ClassModel section) async {
    setState(() => saving = true);
    try {
      await ref.read(currentProfileProvider.notifier).completeSection(section);
    } catch (_) {
      if (!mounted) return;
      setState(() => saving = false);
      ref.invalidate(classesListProvider);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Could not save your section. Check your selection and try again.')));
      await ref.read(currentProfileProvider.notifier).loadProfile();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final cohort = profile?.cohort;
    if (profile == null || cohort == null) return const Scaffold();
    final options = ref.watch(classesListProvider(cohort)).asData?.value;
    final value = options?.length == 1
        ? options!.single
        : (options?.contains(selected) ?? false)
            ? selected
            : null;
    return PopScope(
        canPop: false,
        child: Scaffold(
            appBar: AppBar(
                automaticallyImplyLeading: false,
                title: const Text('Complete your profile'),
                actions: const [SignOutIconButton()]),
            body: SafeArea(
                child: ListView(padding: AppSpacing.screenPadding, children: [
              Text('Select your section',
                  style: Theme.of(context).textTheme.headlineSmall),
              AppSpacing.gapH12,
              Text(
                  '${profile.department?.code ?? 'Department'} · Year ${profile.year}'),
              AppSpacing.gapH12,
              const Text(
                  'Your section determines which class notices and schedules you receive. Later changes require approval from the new section’s CR.'),
              AppSpacing.gapH24,
              SectionField(
                  cohort: cohort,
                  selected: selected,
                  onChanged: (v) => setState(() => selected = v)),
              AppSpacing.gapH24,
              AppButton(
                  label: 'Confirm section',
                  isLoading: saving,
                  onPressed: value == null ? null : () => save(value)),
            ]))));
  }
}

final mySectionRequestProvider =
    FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final profile = ref.watch(currentProfileProvider).valueOrNull;
  if (profile == null || ref.watch(devModeProvider)) return null;
  return ref.watch(profileRepositoryProvider).latestSectionRequest(profile.id);
});

class SectionCorrection extends ConsumerStatefulWidget {
  const SectionCorrection({super.key, required this.profile});
  final ProfileModel profile;
  @override
  ConsumerState<SectionCorrection> createState() => _SectionCorrectionState();
}

class _SectionCorrectionState extends ConsumerState<SectionCorrection> {
  bool busy = false;
  Future<void> change({String? cancel}) async {
    if (busy) return;
    setState(() => busy = true);
    final profile = widget.profile;
    try {
      final repo = ref.read(profileRepositoryProvider);
      if (cancel != null) {
        await repo.decideSection(cancel, 'cancelled');
      } else {
        final options =
            await ref.refresh(classesListProvider(profile.cohort!).future);
        if (!mounted) return;
        final alternatives =
            options.where((c) => c.id != profile.classId).toList();
        final selected = await showDialog<ClassModel>(
            context: context,
            builder: (context) => SimpleDialog(
                    title: const Text('Request section change'),
                    children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                          child: Text(alternatives.isEmpty
                              ? 'There are no other sections in your department and year.'
                              : 'Choose the correct section. Its CR will review your request. You will stay in section ${profile.classModel?.section} until approved.')),
                      for (final c in alternatives)
                        SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, c),
                            child: Text('Request section ${c.section}')),
                      SimpleDialogOption(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel')),
                    ]));
        if (selected == null || !mounted) return;
        if (ref.read(devModeProvider)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Requests are unavailable in preview mode.')));
          return;
        }
        await repo.chooseSection(selected.id, initial: false);
      }
      if (mounted) ref.invalidate(mySectionRequestProvider);
    } catch (_) {
      if (!mounted) return;
      ref.invalidate(mySectionRequestProvider);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Could not update your request. Refresh your profile and try again.')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final latest = ref.watch(mySectionRequestProvider);
    final request = latest.valueOrNull;
    final pending = request?['status'] == 'pending';
    final section = request?['classes']?['section'];
    return Column(children: [
      if (latest.hasError)
        InlineFailure(
            message: 'Could not load section requests.',
            onRetry: () => ref.invalidate(mySectionRequestProvider))
      else if (latest.isLoading)
        const LinearProgressIndicator()
      else ...[
        if (pending)
          Text('Section $section · Awaiting CR approval')
        else if (request?['status'] == 'rejected')
          Text('Your request for section $section was declined.')
        else if (request?['status'] == 'approved' &&
            request?['requested_class'] == widget.profile.classId)
          Text('Your change to section $section was approved.'),
        TextButton.icon(
            icon: Icon(pending ? Icons.close : Icons.swap_horiz),
            label:
                Text(pending ? 'Withdraw request' : 'Request section change'),
            onPressed: busy
                ? null
                : () =>
                    change(cancel: pending ? request!['id'] as String : null)),
      ],
    ]);
  }
}
