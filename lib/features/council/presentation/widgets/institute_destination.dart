import 'package:material_ui/material_ui.dart';

/// Both the tab strip and Overview use the same destinations. Adoption has
/// its own full-screen route, accessible through the overview summary.
enum InstituteDestination {
  overview('Overview', Icons.dashboard_outlined),
  feed('Main Feed', Icons.dynamic_feed_outlined),
  approvals('Approvals', Icons.pending_actions_outlined),
  departments('Departments', Icons.business_outlined),
  mentors('Mentors', Icons.supervisor_account_outlined),
  clubs('Clubs', Icons.groups_outlined),
  announcements('Announcements', Icons.campaign_outlined, 'Notices'),
  members('SC Members', Icons.how_to_reg_outlined),
  admins('Admins', Icons.admin_panel_settings_outlined),
  users('Users', Icons.manage_accounts_outlined),
  structure('Structure', Icons.account_tree_outlined),
  settings('Settings', Icons.settings_outlined),
  moderation('Moderation', Icons.shield_outlined),
  team('Team', Icons.badge_outlined),
  reviews('Reviews', Icons.star_outline_rounded),
  reports('Problem Reports', Icons.report_problem_outlined, 'Reports'),
  health('System Health', Icons.monitor_heart_outlined, 'Health'),
  adoption('Adoption', Icons.insights_outlined);

  const InstituteDestination(this.label, this.icon, [this.shortLabel]);
  final String label;
  final IconData icon;
  final String? shortLabel;

  Widget tab(int pending) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16),
        const SizedBox(width: 6),
        Text(label),
        if (this == approvals && pending > 0) ...[
          const SizedBox(width: 6),
          Badge.count(count: pending),
        ],
      ]);
}
