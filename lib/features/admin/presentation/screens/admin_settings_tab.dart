import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import '../../data/admin_providers.dart';
import '../../data/admin_repository.dart';
import '../widgets/admin_confirm_dialog.dart';

class AdminSettingsTab extends ConsumerWidget {
  const AdminSettingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        _SettingsSection(
          title: 'Platform',
          icon: Icons.tune_rounded,
          children: [
            _SettingRow(
              icon: Icons.email_outlined,
              label: 'Allowed Email Domain',
              value: 'students.vnit.ac.in  •  vnit.ac.in',
              brightness: brightness,
              hint: 'Controlled via ALLOWED_EMAIL_DOMAIN env variable',
            ),
            Divider(height: 20, color: borderColor),
            _SettingRow(
              icon: Icons.shield_outlined,
              label: 'Role Account Domain',
              value: 'roles.collegebuddy.vnit',
              brightness: brightness,
              hint:
                  'Synthetic domain for admin/role accounts — not a real email provider',
            ),
          ],
        ),
        _SettingsSection(
          title: 'App Releases (Android)',
          icon: Icons.system_update_outlined,
          children: [
            Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _showPublishDialog(context, ref),
                  icon: Icon(Icons.upload_outlined,
                      size: 16, color: colorScheme.primary),
                  label: Text('Publish',
                      style:
                          TextStyle(fontSize: 12, color: colorScheme.primary)),
                )),
            Consumer(
                builder: (context, ref, _) => _releaseHistory(context, ref)),
          ],
        ),
        _SettingsSection(
          title: 'Danger Zone',
          icon: Icons.warning_amber_rounded,
          danger: true,
          children: [
            Text(
              'These actions affect the entire platform. '
              'They cannot be undone from the app.',
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              icon: const Icon(Icons.event_repeat_outlined, size: 16),
              label: const Text(
                  'Year Rollover — Remove All Dept Council Assignments'),
              onPressed: () => _showYearRolloverWarning(context),
            ),
          ],
        ),
      ],
    );
  }

  Widget _releaseHistory(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    return ref.watch(adminReleasesProvider).when(
          loading: () => const SizedBox(height: 80, child: LoadingView()),
          error: (e, _) => ErrorView(
              message: AppErrorHandler.message(
                  e, 'We couldn’t load the release history.'),
              onRetry: () => ref.invalidate(adminReleasesProvider)),
          data: (releases) {
            if (releases.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: borderColor),
                ),
                child: Text(
                  'No releases published yet.',
                  style: TextStyle(fontSize: 13, color: textSecondary),
                ),
              );
            }

            return Column(
              children: releases.asMap().entries.map((entry) {
                final i = entry.key;
                final release = entry.value;
                final isLatest = i == 0;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    border: Border.all(
                      color: isLatest
                          ? AppColors.adaptiveSuccess(brightness)
                              .withValues(alpha: 0.5)
                          : borderColor,
                      width: isLatest ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  'v${release.versionName}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: textPrimary,
                                  ),
                                ),
                                Text(
                                  'build ${release.versionCode}',
                                  style: TextStyle(
                                      fontSize: 11, color: textSecondary),
                                ),
                                if (isLatest) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color:
                                          AppColors.adaptiveSuccess(brightness)
                                              .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'LATEST',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.adaptiveSuccess(
                                            brightness),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (release.releaseNotes.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                release.releaseNotes,
                                style: TextStyle(
                                    fontSize: 12, color: textSecondary),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              _formatDate(release.createdAt),
                              style:
                                  TextStyle(fontSize: 11, color: textSecondary),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: AppColors.danger),
                        tooltip: 'Delete release',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _confirmDelete(context, ref, release),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  // ── Publish release dialog ────────────────────────────────────────────────

  void _showPublishDialog(BuildContext context, WidgetRef ref) {
    final versionNameCtrl = TextEditingController();
    final versionCodeCtrl = TextEditingController();
    final apkUrlCtrl = TextEditingController();
    final releaseNotesCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
          title: Text(
            'Publish New Release',
            style: TextStyle(
              color: AppColors.adaptiveTextPrimary(brightness),
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DialogField(
                    ctrl: versionNameCtrl,
                    label: 'Version Name *',
                    hint: 'e.g. 1.2.0',
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  _DialogField(
                    ctrl: versionCodeCtrl,
                    label: 'Version Code *',
                    hint: 'e.g. 12',
                    inputType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Required';
                      }
                      if (int.tryParse(v.trim()) == null) {
                        return 'Must be a number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  _DialogField(
                    ctrl: apkUrlCtrl,
                    label: 'APK URL *',
                    hint: 'https://…/college_buddy.apk',
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  _DialogField(
                    ctrl: releaseNotesCtrl,
                    label: 'Release Notes',
                    hint: 'What changed in this version?',
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text('Cancel',
                  style: TextStyle(
                      color: AppColors.adaptiveTextSecondary(brightness))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(dialogCtx).colorScheme.primary,
                foregroundColor: Theme.of(dialogCtx).colorScheme.onPrimary,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final vName = versionNameCtrl.text.trim();
                final vCode = int.parse(versionCodeCtrl.text.trim());
                final confirmed = await confirmAdminAction(
                  dialogCtx,
                  title: 'Confirm Publish Release',
                  message:
                      'Publish v$vName (build $vCode)?\n\nAll users on older app builds will be prompted to update.',
                  confirmLabel: 'Confirm Publish',
                );
                if (!confirmed) return;
                if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                try {
                  await ref.read(adminRepositoryProvider).publishRelease(
                        versionName: vName,
                        versionCode: vCode,
                        apkUrl: apkUrlCtrl.text.trim(),
                        releaseNotes: releaseNotesCtrl.text.trim(),
                      );
                  ref.invalidate(adminReleasesProvider);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Release published.'),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(AppErrorHandler.message(e,
                            'We couldn’t confirm publication. Check the release list before trying again.',
                            submission: true,
                            duplicate: 'This release already exists.')),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                  }
                }
              },
              child: const Text('Publish'),
            ),
          ],
        );
      },
    );
  }

  // ── Delete release ────────────────────────────────────────────────────────

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, AppReleaseSummary release) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final brightness = Theme.of(ctx).brightness;
        return AlertDialog(
          title: Text('Delete v${release.versionName}?',
              style:
                  TextStyle(color: AppColors.adaptiveTextPrimary(brightness))),
          content: Text(
            'Students still on this version will not receive a push — '
            'they will only be notified when you publish the next release.',
            style: TextStyle(
                fontSize: 13,
                color: AppColors.adaptiveTextSecondary(brightness)),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(adminRepositoryProvider).deleteRelease(release.id);
      ref.invalidate(adminReleasesProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Release deleted.'),
              backgroundColor: AppColors.warning),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppErrorHandler.message(e,
                  'We couldn’t confirm the removal. Refresh the release list.')),
              backgroundColor: AppColors.danger),
        );
      }
    }
  }

  // ── Year rollover warning ─────────────────────────────────────────────────

  void _showYearRolloverWarning(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final brightness = Theme.of(ctx).brightness;
        return AlertDialog(
          title: Text('Year Rollover',
              style: TextStyle(
                  color: AppColors.adaptiveTextPrimary(brightness),
                  fontWeight: FontWeight.bold)),
          content: Text(
            'This will remove ALL department council assignments '
            '(DRs, ADRs, CRs, TNP Reps, Sports Secretaries) across every department.\n\n'
            'Club head assignments and Student Council memberships are NOT affected.\n\n'
            'Run the following SQL in Supabase Studio to perform the rollover:\n\n'
            'DELETE FROM public.department_council_members;',
            style: TextStyle(
                fontSize: 13,
                color: AppColors.adaptiveTextSecondary(brightness)),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close')),
          ],
        );
      },
    );
  }
}

// ── Shared small widgets ──────────────────────────────────────────────────────

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.children,
    this.danger = false,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = danger
        ? theme.colorScheme.error
        : AppColors.adaptivePrimary(theme.brightness);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey(title),
        leading: Icon(icon, color: accent),
        title: Text(title,
            style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700, color: danger ? accent : null)),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.brightness,
    this.hint,
  });

  final IconData icon;
  final String label;
  final String value;
  final Brightness brightness;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textPrimary)),
              const SizedBox(height: 2),
              Text(value,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary)),
              if (hint != null) ...[
                const SizedBox(height: 2),
                Text(hint!,
                    style: TextStyle(fontSize: 11, color: textSecondary)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DialogField extends StatelessWidget {
  const _DialogField({
    required this.ctrl,
    required this.label,
    required this.hint,
    this.maxLines = 1,
    this.inputType = TextInputType.text,
    this.validator,
  });

  final TextEditingController ctrl;
  final String label;
  final String hint;
  final int maxLines;
  final TextInputType inputType;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: ctrl,
      maxLines: maxLines,
      keyboardType: inputType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
      ),
      validator: validator,
    );
  }
}
