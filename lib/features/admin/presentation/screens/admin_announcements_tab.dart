import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/admin_repository.dart';

class AdminAnnouncementsTab extends ConsumerStatefulWidget {
  const AdminAnnouncementsTab({super.key});

  @override
  ConsumerState<AdminAnnouncementsTab> createState() =>
      _AdminAnnouncementsTabState();
}

class _AdminAnnouncementsTabState extends ConsumerState<AdminAnnouncementsTab>
    with AutomaticKeepAliveClientMixin {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _sending = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _review() async {
    if (_sending || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final title = _title.text.trim();
    final body = _body.text.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Send campus announcement?'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Admin · $title',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(body),
            const Divider(height: 32),
            const Text(
                'Everyone who has completed onboarding except you will receive this in their inbox.'),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Edit')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Send')),
        ],
      ),
    );
    if (!mounted || confirmed != true || _sending) return;
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final count =
          await ref.read(adminRepositoryProvider).sendAnnouncement(title, body);
      if (!mounted) return;
      if (count > 0) {
        _title.clear();
        _body.clear();
      }
      messenger.showSnackBar(SnackBar(
          content: Text(count == 0
              ? 'No eligible recipients. Your draft is still here.'
              : 'Sent to $count ${count == 1 ? "inbox" : "inboxes"}.')));
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(const SnackBar(
            content: Text(
                'Could not confirm delivery. Check before sending again.')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const CampusHeader(
                    icon: Icons.campaign_outlined,
                    title: 'Campus announcement',
                    subtitle:
                        'Send an in-app notification to everyone else who has completed onboarding. People with phone alerts enabled will also receive a push notification.'),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _title,
                  enabled: !_sending,
                  maxLength: 80,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                      labelText: 'Title', border: OutlineInputBorder()),
                  validator: (v) => v!.trim().isEmpty ? 'Enter a title' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _body,
                  enabled: !_sending,
                  maxLength: 500,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(
                      labelText: 'Message',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder()),
                  validator: (v) =>
                      v!.trim().isEmpty ? 'Enter a message' : null,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _sending ? null : _review,
                  icon: const Icon(Icons.campaign_outlined),
                  label: Text(_sending ? 'Sending…' : 'Review announcement'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
