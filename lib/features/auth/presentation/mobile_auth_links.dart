import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../../core/widgets/loading_view.dart';
import '../data/google_sign_in.dart';

final mobileAuthLinksProvider = Provider<Stream<Uri>>(
  (_) => AppLinks().uriLinkStream,
);

/// Handles both initial and warm links on Android and iOS.
class MobileAuthLinks extends ConsumerStatefulWidget {
  const MobileAuthLinks({super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<MobileAuthLinks> createState() => _MobileAuthLinksState();
}

class _MobileAuthLinksState extends ConsumerState<MobileAuthLinks> {
  late final StreamSubscription<Uri> _links;
  bool _verifying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _links = ref.read(mobileAuthLinksProvider).listen(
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
    final callback = Uri.parse(mobileAuthCallback);
    if (!mounted ||
        _verifying ||
        uri.scheme != callback.scheme ||
        uri.authority != callback.authority ||
        (uri.path.isNotEmpty && uri.path != callback.path)) {
      return;
    }

    final auth = ref.read(supabaseClientProvider).auth;
    if (auth.currentUser != null) return;
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await GoogleSignIn.takePending();
      if (!mounted) return;
      final params = GoogleSignIn.callbackParams(uri);
      final code = params['code'];
      if (GoogleSignIn.hasError(params)) {
        final reason = GoogleSignIn.callbackError(params);
        if (reason == null) {
          setState(() => _verifying = false);
        } else {
          _fail(reason);
        }
        return;
      }
      if (code == null || code.isEmpty) {
        _fail(GoogleSignIn.failed);
        return;
      }
      await auth.exchangeCodeForSession(code);
      if (!mounted) return;
      final user = auth.currentUser;
      if (user == null) {
        _fail(GoogleSignIn.failed);
        return;
      }
      // A cold-start callback can complete before the first auth stream event.
      if (ref.read(currentUserProvider)?.id != user.id) {
        ref.invalidate(currentUserProvider);
      }
      widget.router.go(AppRoutes.finishSignIn);
      setState(() => _verifying = false);
    } catch (error) {
      _fail(GoogleSignIn.failure(error));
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
          const Material(child: LoadingView(message: 'Finishing sign-in…')),
        if (_error != null) ...[
          const ModalBarrier(dismissible: false, color: Colors.black54),
          AlertDialog(
            scrollable: true,
            title: const Text('Sign-in incomplete'),
            content: Text(_error!),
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
