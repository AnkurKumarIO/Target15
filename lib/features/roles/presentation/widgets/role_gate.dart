import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/features/roles/domain/app_role.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';

/// Declaratively toggles UI widgets based on role.
/// NOTE: UI hiding is only convenience; real enforcement MUST be in RLS policies.
class RoleGate extends ConsumerWidget {
  const RoleGate({
    super.key,
    required this.allowedRoles,
    required this.child,
    this.fallback = const SizedBox.shrink(),
    this.scopeId,
  });

  /// The roles that are permitted to see [child].
  final List<AppRole> allowedRoles;

  /// The widget shown if the user possesses at least one of [allowedRoles].
  final Widget child;

  /// The widget shown if the user does NOT possess the required roles.
  final Widget fallback;

  /// Optional scope ID (e.g. specific classId for classRep or clubId for clubMember).
  final String? scopeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rolesAsync = ref.watch(currentUserRolesProvider);

    return rolesAsync.maybeWhen(
      data: (rolesState) {
        if (rolesState.isAdmin) {
          return child;
        }

        final hasMatch = allowedRoles.any((role) {
          if (role == AppRole.classRep && scopeId != null) {
            return rolesState.isClassRepOf(scopeId);
          }
          if (role == AppRole.clubMember && scopeId != null) {
            return rolesState.isClubMemberOf(scopeId);
          }
          return rolesState.hasRole(role);
        });

        return hasMatch ? child : fallback;
      },
      orElse: () => fallback,
    );
  }
}
