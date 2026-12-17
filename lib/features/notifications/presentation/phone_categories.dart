import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/supabase/supabase_client.dart';

const phoneCategories = {
  'academic': 'Class and department',
  'placement': 'Training and placement',
  'sports': 'Sports and intramurals',
  'clubs': 'Clubs',
  'mentor': 'Mentorship',
  'campus': 'Campus and Council',
  'lost': 'Lost and Found',
};

final mutedCategoriesProvider =
    FutureProvider.autoDispose<Set<String>>((ref) async {
  final id = ref.watch(currentUserProvider)?.id;
  if (id == null) return {};
  final row = await ref
      .watch(supabaseClientProvider)
      .from('phone_preferences')
      .select('muted')
      .eq('user_id', id)
      .maybeSingle();
  return (row?['muted'] as List? ?? []).cast<String>().toSet();
});

class PhoneCategories extends ConsumerStatefulWidget {
  const PhoneCategories({super.key});
  @override
  ConsumerState<PhoneCategories> createState() => _PhoneCategoriesState();
}

class _PhoneCategoriesState extends ConsumerState<PhoneCategories> {
  bool saving = false;
  Future<void> change(Set<String> muted, String key, bool enabled) async {
    final id = ref.read(currentUserProvider)?.id;
    if (id == null || saving) return;
    final next = {...muted};
    if (enabled) {
      next.remove(key);
    } else {
      next.add(key);
    }
    setState(() => saving = true);
    try {
      await ref
          .read(supabaseClientProvider)
          .from('phone_preferences')
          .upsert({'user_id': id, 'muted': next.toList()});
      if (mounted) ref.invalidate(mutedCategoriesProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not save alert preferences. Please retry.')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
      trailing: const Icon(Icons.tune),
      title: const Text('Phone alert categories'),
      subtitle: const Text(
          'Applies to all your devices. Your inbox keeps every message. Admin and submission alerts stay on while phone alerts are enabled.'),
      onTap: () => showModalBottomSheet<void>(
          context: context,
          useSafeArea: true,
          builder: (_) => Consumer(builder: (context, ref, _) {
                final state = ref.watch(mutedCategoriesProvider);
                return state.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (_, __) => TextButton(
                        onPressed: () =>
                            ref.invalidate(mutedCategoriesProvider),
                        child: const Text('Retry loading alert preferences')),
                    data: (muted) => ListView(shrinkWrap: true, children: [
                          for (final item in phoneCategories.entries)
                            SwitchListTile(
                                title: Text(item.value),
                                value: !muted.contains(item.key),
                                onChanged: state.isLoading
                                    ? null
                                    : (value) {
                                        if (!saving && mounted) {
                                          Navigator.pop(context);
                                          change(muted, item.key, value);
                                        }
                                      })
                        ]));
              })));
}
