import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/error_view.dart';
import 'team_credits.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/acm_credit.dart';
import '../../core/widgets/app_logo.dart';

final installedVersionProvider = FutureProvider<String>(
    (ref) async => (await PackageInfo.fromPlatform()).version);

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  static const _helpPage = _Info('Help & Support', _help);
  static const _privacyPage = _Info('Privacy Information', _privacy);

  static void openHelp(BuildContext context) => _open(context, _helpPage);
  static void openPrivacy(BuildContext context) => _open(context, _privacyPage);
  static void open(BuildContext context) => _open(context, const AboutScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(installedVersionProvider).valueOrNull;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return _Page('About College Buddy', [
      const Center(child: AppLogo(width: 138)),
      const SizedBox(height: 12),
      Text('College Buddy',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800)),
      if (version != null && version.isNotEmpty)
        Text('Version $version',
            textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
      const SizedBox(height: 20),
      const Text(
          'One place for VNIT students to follow campus news, find class updates and discover clubs and events.',
          textAlign: TextAlign.center),
      const SizedBox(height: 24),
      _Banner(
        colors: [
          dark ? AppColors.selectedDark : AppColors.champagne,
          AppColors.adaptiveSurface(theme.brightness)
        ],
        line: logoGold(dark),
        child: Row(children: [
          const AcmMark(size: 48),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('DESIGNED AND DEVELOPED BY', style: _caption(context)),
                const SizedBox(height: 4),
                Text('ACM VNIT',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Text('Student Chapter · VNIT Nagpur',
                    style: theme.textTheme.bodySmall),
              ])),
        ]),
      ),
      const _Label('Project'),
      const _Group([
        _Entry(Icons.people_outline, 'Development Team', _Team()),
        _Entry(Icons.chat_bubble_outline, 'Help & Support', _helpPage),
        _Entry(Icons.shield_outlined, 'Privacy Information', _privacyPage),
      ]),
    ]);
  }
}

void _open(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

class _Page extends StatelessWidget {
  const _Page(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
                      children: children)),
            )),
      );
}

TextStyle _caption(BuildContext context) => TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1,
    color: logoGold(Theme.of(context).brightness == Brightness.dark));

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Text(text.toUpperCase(), style: _caption(context)));
}

class _Group extends StatelessWidget {
  const _Group(this.items);
  final List<Widget> items;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (final (index, item) in items.indexed) ...[
            if (index != 0) const Divider(height: 1, indent: 16, endIndent: 16),
            item,
          ],
        ]),
      );
}

class _Entry extends StatelessWidget {
  const _Entry(this.icon, this.title, this.page);
  final IconData icon;
  final String title;
  final Widget page;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: _caption(context).color, size: 21),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right, size: 20),
        onTap: () => _open(context, page),
      );
}

class _Team extends ConsumerWidget {
  const _Team();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(teamCreditsProvider);
    final cached =
        live.hasError ? ref.watch(savedCreditsProvider).valueOrNull : null;
    final items = live.asData?.value ?? cached;
    return _Page('Development Team', [
      const _Banner(
        colors: [Color(0xff15191e), Color(0xff203445)],
        line: Color(0xff8aceff),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AcmMark(size: 46),
            SizedBox(width: 12),
            Expanded(
                child: Text('ACM VNIT',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.white))),
          ]),
          SizedBox(height: 14),
          Text('Meet the team',
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          SizedBox(height: 4),
          Text(
              'College Buddy was developed by ACM VNIT in collaboration with Student Council VNIT.',
              style: TextStyle(color: Color(0xffd2dae0), height: 1.5)),
        ]),
      ),
      if (live.isLoading)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator())),
      if (live.hasError && !live.isLoading)
        Padding(
            padding: const EdgeInsets.only(top: 20),
            child: InlineFailure(
              message: cached == null
                  ? 'We couldn’t load the team.'
                  : 'Showing previously saved credits.',
              onRetry: () {
                ref.invalidate(savedCreditsProvider);
                ref.invalidate(teamCreditsProvider);
              },
            )),
      if (items != null)
        for (final section in CreditSection.values)
          if (items.any((item) => item.section == section)) ...[
            _Label(section.title),
            _Group([
              for (final item in items.where((item) => item.section == section))
                _CreditTile(item)
            ]),
          ],
    ]);
  }
}

class _CreditTile extends StatelessWidget {
  const _CreditTile(this.item);
  final TeamCredit item;

  Future<void> _visit(BuildContext context, Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The device may not have a browser available.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('We couldn’t open this profile.')));
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: dark ? AppColors.selectedDark : AppColors.champagne,
        foregroundColor: logoGold(dark),
        child: Text(item.name.characters.first.toUpperCase()),
      ),
      title: Text(item.name),
      subtitle: item.contribution.isEmpty &&
              item.github.isEmpty &&
              item.linkedin.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (item.contribution.isNotEmpty) Text(item.contribution),
              Wrap(children: [
                if (item.github.isNotEmpty)
                  TextButton(
                      onPressed: () => _visit(
                          context, Uri.https('github.com', '/${item.github}')),
                      child: const Text('GitHub')),
                if (item.linkedin.isNotEmpty)
                  TextButton(
                      onPressed: () => _visit(
                          context,
                          Uri.https(
                              'www.linkedin.com', '/in/${item.linkedin}')),
                      child: const Text('LinkedIn')),
              ]),
            ]),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(
      {required this.colors, required this.line, required this.child});
  final List<Color> colors;
  final Color line;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(colors: colors)),
          child: CustomPaint(
              painter: _Diamonds(line),
              child: Padding(padding: const EdgeInsets.all(18), child: child)),
        ),
      );
}

class _Diamonds extends CustomPainter {
  const _Diamonds(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = color.withValues(alpha: .16);
    canvas.translate(size.width - 30, size.height / 2);
    for (double r = 20; r <= 128; r += 12) {
      canvas.drawPath(
          Path()
            ..moveTo(0, -r)
            ..lineTo(r, 0)
            ..lineTo(0, r)
            ..lineTo(-r, 0)
            ..close(),
          paint);
    }
  }

  @override
  bool shouldRepaint(_Diamonds oldDelegate) => color != oldDelegate.color;
}

const _help = [
  (
    'Signing in',
    'Select Continue with Google and choose your VNIT account. If you have several accounts, use your @students.vnit.ac.in or @vnit.ac.in address. Administrators can use Admin / System login.'
  ),
  (
    'Missing phone alerts',
    'Check phone alerts in Settings and allow notifications for College Buddy in your device settings. You can still read updates using the bell in the app.'
  ),
  (
    'Missing dashboard',
    'Check your role under Account & Roles in Settings. If your appointment is missing, contact your council or club lead.'
  ),
  (
    'Reporting a problem',
    'Tell your class representative what happened and include the app version shown in About College Buddy. Leave out passwords, sign-in links and personal details.'
  ),
];

const _privacy = [
  (
    'Account and profile',
    'College Buddy uses your college email to sign you in. Your name, roll number, department, year and class help identify you in campus directories and class lists.'
  ),
  (
    'Posts and attachments',
    'People in the audience you choose may see your name, posting role and attachments. Check the audience before you publish.'
  ),
  (
    'Phone alerts',
    'When you enable alerts, the app registers a device token to deliver notifications. You can turn off phone alerts in Settings.'
  ),
  (
    'Shared devices',
    'Your session can stay active between visits. Sign out in Settings before handing a shared phone to someone else.'
  ),
];

class _Info extends StatelessWidget {
  const _Info(this.title, this.sections);
  final String title;
  final List<(String, String)> sections;

  @override
  Widget build(BuildContext context) => _Page(title, [
        for (final (heading, body) in sections) ...[
          Text(heading, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(body,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(height: 1.5)),
          const SizedBox(height: 24),
        ]
      ]);
}
