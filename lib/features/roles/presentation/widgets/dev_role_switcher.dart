import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import '../../../auth/data/dev_auth_provider.dart';
import '../role_provider.dart';

/// A persistent banner shown only in dev mode.
/// Wraps any screen as a Stack overlay — drop it into AppShell and
/// CouncilDashboardScreen so it's visible everywhere during development.
///
/// Usage:
/// ```dart
/// DevRoleSwitcher(child: yourWidget)
/// ```
class DevRoleSwitcher extends ConsumerWidget {
  const DevRoleSwitcher({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDevMode = ref.watch(devModeProvider);
    if (!isDevMode) return child;

    return Stack(
      children: [
        child,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _DevBanner(),
        ),
      ],
    );
  }
}

class _DevBanner extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentRole = ref.watch(studentViewModeProvider)
        ? DevPreviewRole.student
        : ref.watch(devRoleProvider);

    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A2E),
          border: Border(
            top: BorderSide(
              color: Colors.amber.withValues(alpha: 0.6),
              width: 1.5,
            ),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              // Dev indicator dot
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Colors.amber,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'DEV',
                style: TextStyle(
                  color: Colors.amber,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(width: 10),

              // Role chips — scrollable row
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: DevPreviewRole.values.map((role) {
                      final isSelected = role == currentRole;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _RoleChip(
                          role: role,
                          isSelected: isSelected,
                          onTap: () => _switchRole(context, ref, role),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _switchRole(
    BuildContext context,
    WidgetRef ref,
    DevPreviewRole role,
  ) {
    ref.read(studentViewModeProvider.notifier).state = false;
    ref.read(clubHeadViewModeProvider.notifier).state =
        role == DevPreviewRole.clubHead ||
        role == DevPreviewRole.clubCoreMember;
    ref.read(devRoleProvider.notifier).setRole(role);
    ref.read(activeDashboardProvider.notifier).state = null;

    final rolesState = devRolesStateFor(role);
    if (rolesState.isAdmin) {
      context.go(AppRoutes.adminDashboard);
    } else if (rolesState.isCouncilMember) {
      context.go(AppRoutes.councilDashboard);
    } else if (rolesState.isDeptCouncilLead) {
      context.go(AppRoutes.drDashboard);
    } else if (rolesState.isCr) {
      context.go(AppRoutes.crDashboard);
    } else if (rolesState.isTnpRep) {
      context.go('${AppRoutes.academics}?tab=tnp');
    } else if (rolesState.isSportsSec) {
      context.go(AppRoutes.sports);
    } else if (rolesState.isClubHeadAnywhere) {
      context.go(AppRoutes.clubs);
    } else {
      context.go(AppRoutes.mainPage);
    }
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.role,
    required this.isSelected,
    required this.onTap,
  });

  final DevPreviewRole role;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.amber
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? Colors.amber
                : Colors.white.withValues(alpha: 0.15),
            width: 1,
          ),
        ),
        child: Text(
          role.label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected ? const Color(0xFF1A1A2E) : Colors.white70,
          ),
        ),
      ),
    );
  }
}
