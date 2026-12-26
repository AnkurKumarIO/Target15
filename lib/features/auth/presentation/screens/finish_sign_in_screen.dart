import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/supabase/supabase_client.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../profile/presentation/profile_controller.dart';
import '../../data/google_sign_in.dart';
import '../auth_controller.dart';

/// The router leaves this screen as soon as the profile and roles are ready.
class FinishSignInScreen extends ConsumerWidget {
  const FinishSignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user != null &&
        (!GoogleSignIn.hasGoogleIdentity(user) ||
            !GoogleSignIn.collegeEmail(user.email))) {
      return Scaffold(
          body: SafeArea(
              child: ErrorView(
        title: 'College account required',
        message: GoogleSignIn.collegeAccounts,
        retryLabel: 'Use another account',
        onRetry: () async {
          ref.read(signOutRequestedProvider.notifier).state = true;
          try {
            await ref
                .read(supabaseClientProvider)
                .auth
                .signOut(scope: SignOutScope.local);
          } catch (_) {
            if (!context.mounted) return;
            ref.read(signOutRequestedProvider.notifier).state = false;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content:
                    Text('We couldn’t switch accounts. Please try again.')));
          }
        },
      )));
    }
    final profile = ref.watch(currentProfileProvider);
    if (!profile.isLoading &&
        (profile.hasError || profile.valueOrNull == null)) {
      return Scaffold(
          body: SafeArea(
              child: ErrorView(
        message: 'We couldn’t load your college profile.',
        onRetry: () => ref.read(currentProfileProvider.notifier).loadProfile(),
      )));
    }
    return const Scaffold(body: LoadingView(message: 'Finishing sign-in…'));
  }
}
