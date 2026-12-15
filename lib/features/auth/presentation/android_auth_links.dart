import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../../core/widgets/loading_view.dart';

final androidAuthLinksProvider = Provider<Stream<Uri>>(
  (_) => AppLinks().uriLinkStream,
);

/// Handles both the initial Android intent and links received while running.
class AndroidAuthLinks extends ConsumerStatefulWidget {
  const AndroidAuthLinks(
      {super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<AndroidAuthLinks> createState() => _AndroidAuthLinksState();
}

class _AndroidAuthLinksState extends ConsumerState<AndroidAuthLinks> {
  late final StreamSubscription<Uri> _links;
  bool _verifying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _links = ref.read(androidAuthLinksProvider).listen(
          _handle,
          onError: (Object _) => _fail('The sign-in link could not be opened.'),
        );
  }

  void _fail(String reason) {
    if (!mounted) return;
    setState(() {
      _verifying = false;
      _error = reason;
    });
  }

  Future<void> _handle(Uri uri) async {
    final callback = Uri.parse(androidAuthCallback);
    if (!mounted ||
        _verifying ||
        uri.scheme != callback.scheme ||
        uri.authority != callback.authority ||
        (uri.path.isNotEmpty && uri.path != callback.path)) {
      return;
    }

    final auth = ref.read(supabaseClientProvider).auth;
    if (auth.currentUser != null) return;
    final code = uri.queryParameters['code'];
    if (uri.queryParameters.containsKey('error') ||
        uri.fragment.contains('error=')) {
      _fail('This link is invalid or has expired.');
      return;
    }
    if (code == null || code.isEmpty) {
      _fail('The email link opened College Buddy without a verification code.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      // Supabase checks the locally stored PKCE verifier before signing in.
      await auth.exchangeCodeForSession(code);
      if (!mounted) return;
      if (auth.currentUser == null) {
        _fail('We couldn’t finish signing you in.');
        return;
      }
      // Replace the entire email/login stack, including a pushed OTP screen.
      // The normal redirect chooses password setup, onboarding or a dashboard.
      widget.router.go(AppRoutes.createPassword);
      setState(() => _verifying = false);
    } catch (_) {
      _fail(
          'We couldn’t verify this link. It may have expired or already been used.');
    }
  }

  @override
  void dispose() {
    _links.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_verifying)
          const Material(child: LoadingView(message: 'Verifying your email…')),
        if (_error != null) ...[
          const ModalBarrier(dismissible: false, color: Colors.black54),
          AlertDialog(
            scrollable: true,
            title: const Text('Sign-in incomplete'),
            content: Text(
                '$_error\n\nRequest a new link from Sign Up on this phone, then open only the newest email.'),
            actions: [
              TextButton(
                onPressed: () => setState(() => _error = null),
                child: const Text('Got it'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
