import 'package:college_buddy/core/widgets/acm_credit.dart';
import 'package:college_buddy/features/about/about_screen.dart';
import 'package:college_buddy/core/errors/app_error_handler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/widgets/app_button.dart';
import 'package:college_buddy/core/env/app_env.dart';
import '../widgets/campus_welcome.dart';
import '../auth_controller.dart';
import '../../data/google_sign_in.dart';
import '../widgets/role_login_form.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  // Admin panel visibility
  bool _showAdminLogin = false;

  @override
  void initState() {
    super.initState();
    _maybeShowOAuthFailure();
  }

  void _maybeShowOAuthFailure() {
    final message = ref.read(webAuthNoticeProvider);
    if (message == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(webAuthNoticeProvider.notifier).state = null;
      _showErrorSnackBar(message);
    });
  }

  // ─── Sign In: College Google ────────────────────────────────────────────────
  Future<void> _handleGoogleSignIn() async {
    final success = await ref
        .read(authControllerProvider.notifier)
        .signInWithCollegeGoogle();
    if (mounted && !success) {
      _showErrorSnackBar(
          GoogleSignIn.failure(ref.read(authControllerProvider).error));
    }
  }

  void _showErrorSnackBar(String message) {
    final msg = AppErrorHandler.message(
        ref.read(authControllerProvider).error, message);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  final _adminPanel = GlobalKey();

  void _toggleAdmin() {
    FocusScope.of(context).unfocus();
    setState(() => _showAdminLogin = !_showAdminLogin);
    if (!_showAdminLogin) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final panel = _adminPanel.currentContext;
      if (panel != null) {
        Scrollable.ensureVisible(panel,
            alignment: .2,
            duration: MediaQuery.disableAnimationsOf(panel)
                ? Duration.zero
                : const Duration(milliseconds: 260),
            curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final background = AppColors.adaptiveBackground(brightness);
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
            gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            dark ? const Color(0xff19181a) : const Color(0xfffbf4e6),
            background
          ],
          stops: const [0, .55],
        )),
        child: SafeArea(
            child: Center(
                child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 510),
          child: LayoutBuilder(builder: (context, constraints) {
            final height =
                constraints.maxHeight + MediaQuery.viewInsetsOf(context).bottom;
            final compact = height < 778;
            final sceneHeight = (constraints.maxWidth * 193 / 372)
                .clamp(0.0, (height * .26).clamp(118.0, 246.0))
                .toDouble();
            return CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                    child: CampusWelcome(
                        compact: compact, sceneHeight: sceneHeight)),
                SliverFillRemaining(
                    hasScrollBody: false, child: _panel(context, compact)),
              ],
            );
          }),
        ))),
      ),
    );
  }

  Widget _panel(BuildContext context, bool compact) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final secondary = AppColors.adaptiveTextSecondary(brightness);
    final border = AppColors.adaptiveBorder(brightness);
    final loading = ref.watch(authControllerProvider).isLoading;
    return Container(
      padding: EdgeInsets.fromLTRB(
          compact ? 18 : 24, compact ? 16 : 26, compact ? 18 : 24, 8),
      decoration: BoxDecoration(
        color: AppColors.adaptiveSurface(brightness),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(color: border),
        boxShadow: const [
          BoxShadow(
              color: Color(0x07684613), blurRadius: 26, offset: Offset(0, -7))
        ],
      ),
      child:
          Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Column(children: [
          const Text('Welcome to VNIT',
              textAlign: TextAlign.center, style: AppTextStyles.titleLarge),
          const SizedBox(height: 6),
          Text('Sign in with your college Google account.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: secondary)),
          SizedBox(height: compact ? 12 : 20),
          AppButton(
            label: 'Continue with Google',
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            icon: Image.asset('assets/images/google_sign_in.png',
                width: 34, height: 34, excludeFromSemantics: true),
            isLoading: loading,
            onPressed: _handleGoogleSignIn,
          ),
          SizedBox(height: compact ? 10 : 15),
          Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final domain in {AppEnv.allowedEmailDomain, 'vnit.ac.in'})
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                        color: brightness == Brightness.dark
                            ? AppColors.selectedDark
                            : AppColors.champagne,
                        borderRadius: BorderRadius.circular(8)),
                    child: Text('@$domain',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accentInk(brightness))),
                  ),
              ]),
          SizedBox(height: compact ? 4 : 10),
          Semantics(
              expanded: _showAdminLogin,
              child: TextButton(
                key: const Key('adminLoginToggle'),
                onPressed: _toggleAdmin,
                style: TextButton.styleFrom(foregroundColor: secondary),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.admin_panel_settings_outlined, size: 18),
                  const SizedBox(width: 7),
                  Flexible(
                      child: Text(
                          _showAdminLogin
                              ? 'Hide system login'
                              : 'Admin / System login',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w500))),
                  const SizedBox(width: 4),
                  Icon(
                      _showAdminLogin
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      size: 18),
                ]),
              )),
          if (_showAdminLogin)
            Padding(
                key: _adminPanel,
                padding: const EdgeInsets.only(top: 8, bottom: 16),
                child: const RoleLoginForm()),
        ]),
        Column(children: [
          Divider(color: border, height: compact ? 12 : 24),
          TextButton(
              onPressed: () => AboutScreen.open(context),
              child: const AcmCredit()),
          Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                    onPressed: () => AboutScreen.openPrivacy(context),
                    child: Text('Privacy',
                        style: TextStyle(color: secondary, fontSize: 12))),
                Icon(Icons.circle,
                    size: 3, color: AppColors.accentInk(brightness)),
                TextButton(
                    onPressed: () => AboutScreen.openHelp(context),
                    child: Text('Help & support',
                        style: TextStyle(color: secondary, fontSize: 12))),
              ]),
        ]),
      ]),
    );
  }
}
