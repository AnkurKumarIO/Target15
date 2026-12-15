import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/roles/presentation/role_provider.dart';
import '../errors/app_error_handler.dart';
import '../supabase/supabase_client.dart';
import 'error_view.dart';

/// Keep the navigator mounted so failed refreshes do not discard form drafts.
class RecoveryLayer extends ConsumerStatefulWidget {
  const RecoveryLayer(
      {super.key, required this.disconnected, required this.child});
  final Widget child;
  final ValueListenable<bool> disconnected;

  @override
  ConsumerState<RecoveryLayer> createState() => _RecoveryLayerState();
}

class _RecoveryLayerState extends ConsumerState<RecoveryLayer> {
  bool _expired = false;

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateChangesProvider, (previous, next) {
      final state = next.valueOrNull;
      if (state?.session != null) {
        ref.read(signOutRequestedProvider.notifier).state = false;
        if (_expired) setState(() => _expired = false);
      } else if (state?.event == AuthChangeEvent.signedOut &&
          previous?.valueOrNull?.session != null &&
          !ref.read(signOutRequestedProvider)) {
        setState(() => _expired = true);
      }
    });
    final user = ref.watch(currentUserProvider);
    final roles = user == null ? null : ref.watch(rawUserRolesProvider);

    final blocked = _expired || roles?.hasError == true;
    final colors = Theme.of(context).colorScheme;
    return ValueListenableBuilder<bool>(
        valueListenable: widget.disconnected,
        builder: (context, offline, _) => Column(children: [
              if (offline)
                Material(
                  color: colors.tertiaryContainer,
                  child: SafeArea(
                      bottom: false,
                      child: Semantics(
                          liveRegion: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: Row(children: [
                              Icon(Icons.cloud_off_outlined,
                                  color: colors.onTertiaryContainer, size: 19),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: Text(
                                      'Connection interrupted. Reconnecting…',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color:
                                                  colors.onTertiaryContainer))),
                            ]),
                          ))),
                ),
              Expanded(
                  child: Stack(fit: StackFit.expand, children: [
                MediaQuery.removePadding(
                    context: context,
                    removeTop: offline,
                    child: ExcludeFocus(
                        excluding: blocked,
                        child: ExcludeSemantics(
                            excluding: blocked, child: widget.child))),
                if (blocked)
                  const ModalBarrier(dismissible: false, color: Colors.black54),
                if (_expired)
                  AlertDialog(
                      title: const Text('Session expired'),
                      content: const Text(
                          'Sign in again to continue using College Buddy.'),
                      actions: [
                        FilledButton(
                            onPressed: () => setState(() => _expired = false),
                            child: const Text('Sign in'))
                      ])
                else if (roles?.hasError == true)
                  Material(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: SafeArea(
                          child: ErrorView(
                              title: 'Unable to load your roles',
                              message: AppErrorHandler.message(roles!.error,
                                  'We couldn’t confirm your dashboard access. Please try again.'),
                              onRetry: roles.isLoading
                                  ? null
                                  : () => ref
                                      .invalidate(currentUserRolesProvider)))),
              ]))
            ]));
  }
}
