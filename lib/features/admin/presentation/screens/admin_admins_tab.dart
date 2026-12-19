import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/core/widgets/empty_view.dart';
import 'package:college_buddy/core/widgets/error_view.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:college_buddy/features/council/presentation/widgets/user_search_delegate.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../data/admin_providers.dart';
import '../../data/admin_repository.dart';
import '../widgets/admin_confirm_dialog.dart';

/// Dedicated Admin roster tab showing every account with `admin` privileges
/// so admins can audit access and add/remove admins with explicit confirmation.
class AdminAdminsTab extends ConsumerWidget {
  const AdminAdminsTab({super.key});

  Future<void> _addAdmin(
    BuildContext context,
    WidgetRef ref,
    List<AdminUserRecord> currentAdmins,
  ) async {
    final profile = await showSearch(
      context: context,
      delegate: UserSearchDelegate(ref),
    );
    if (profile == null || !context.mounted) return;

    final alreadyAdmin = currentAdmins.any((a) => a.id == profile.id);
    if (alreadyAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${profile.fullName ?? profile.email} is already an Admin.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final displayName = profile.fullName?.trim().isNotEmpty == true
        ? profile.fullName!.trim()
        : profile.email;
    final rollInfo = (profile.rollNo?.trim().isNotEmpty ?? false)
        ? ' (${profile.rollNo!.trim()})'
        : '';

    final confirmed = await confirmAdminAction(
      context,
      title: 'Confirm Add Admin',
      message:
          'Grant full System Administrator access to $displayName$rollInfo?\n\n'
          'They will appear in this Admins list and be able to manage users, roles, structure, and app settings. Their existing roles will be preserved.',
      confirmLabel: 'Confirm Add Admin',
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(adminRepositoryProvider).grantUserRole(profile.id, 'admin');
      ref.invalidate(adminUsersProvider);
      ref.invalidate(adminElevatedUsersProvider);
      ref.invalidate(adminStatsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$displayName$rollInfo added as Admin.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(
                e,
                'Could not grant Admin access. Please try again.',
              ),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _removeAdmin(
    BuildContext context,
    WidgetRef ref,
    AdminUserRecord admin,
    List<AdminUserRecord> allAdmins,
    String? currentUserId,
  ) async {
    if (currentUserId != null && admin.id == currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You cannot remove your own Admin access from the app.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }
    if (allAdmins.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least one Admin must remain on the platform.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    final displayName = admin.fullName?.trim().isNotEmpty == true
        ? admin.fullName!.trim()
        : admin.email;
    final rollInfo = (admin.rollNo?.trim().isNotEmpty ?? false)
        ? ' (${admin.rollNo!.trim()})'
        : '';

    final confirmed = await confirmAdminAction(
      context,
      title: 'Confirm Remove Admin',
      message:
          'Remove System Administrator access from $displayName$rollInfo?\n\n'
          'They will lose access to the Admin Console immediately, while any student or council roles they hold will remain intact.',
      confirmLabel: 'Remove Admin',
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(adminRepositoryProvider).removeUserRole(admin.id, 'admin');
      ref.invalidate(adminUsersProvider);
      ref.invalidate(adminElevatedUsersProvider);
      ref.invalidate(adminStatsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Admin access removed for $displayName.'),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppErrorHandler.message(
                e,
                'Could not confirm removal. Refresh the Admins list.',
              ),
            ),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    final isStudentView = ref.watch(studentViewModeProvider);
    if (rolesState == null || !rolesState.isAdmin || isStudentView) {
      return const Center(child: Text('Admin access required.'));
    }

    final adminsAsync = ref.watch(adminUsersProvider);
    final currentUserId = ref.watch(currentUserProvider)?.id;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final borderColor = AppColors.adaptiveBorder(brightness);
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);

    return adminsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
        message: AppErrorHandler.message(e, 'We couldn’t load the admins list.'),
        onRetry: () => ref.invalidate(adminUsersProvider),
      ),
      data: (admins) => RefreshIndicator(
        color: colorScheme.primary,
        onRefresh: () async => ref.invalidate(adminUsersProvider),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: CampusHeader(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                icon: Icons.admin_panel_settings_outlined,
                title: 'System Admins (${admins.length})',
                subtitle:
                    'Everyone listed below has full Admin Dashboard access. Review this list regularly.',
                action: FilledButton.icon(
                  onPressed: () => _addAdmin(context, ref, admins),
                  icon: const Icon(Icons.person_add_outlined, size: 16),
                  label: const Text('Add Admin'),
                ),
              ),
            ),
            if (admins.isEmpty)
              const SliverFillRemaining(
                child: EmptyView(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'No Admins Found',
                  subtitle: 'Accounts with the Admin role will appear here.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                sliver: SliverList.separated(
                  itemCount: admins.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final admin = admins[index];
                    final isSelf =
                        currentUserId != null && admin.id == currentUserId;
                    final displayName =
                        admin.fullName?.trim().isNotEmpty == true
                            ? admin.fullName!.trim()
                            : admin.email;
                    final initial = displayName[0].toUpperCase();
                    final metaParts = [
                      if (admin.rollNo?.trim().isNotEmpty ?? false)
                        admin.rollNo!.trim(),
                      if (admin.departmentCode?.trim().isNotEmpty ?? false)
                        admin.departmentCode!.trim(),
                      if (admin.year != null) 'Year ${admin.year}',
                    ];

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colorScheme.surface,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusLg),
                        border: Border.all(
                          color: isSelf
                              ? colorScheme.primary.withValues(alpha: 0.4)
                              : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 21,
                            backgroundColor:
                                AppColors.danger.withValues(alpha: 0.14),
                            child: Text(
                              initial,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        displayName,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: textPrimary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isSelf) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: colorScheme.primary
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'YOU',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  admin.email,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: textSecondary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (metaParts.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    metaParts.join(' · '),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!isSelf)
                            IconButton(
                              tooltip: 'Remove Admin',
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                color: AppColors.danger,
                                size: 20,
                              ),
                              onPressed: () => _removeAdmin(
                                context,
                                ref,
                                admin,
                                admins,
                                currentUserId,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
