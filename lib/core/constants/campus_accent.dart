import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

/// Dark ink on pale badges, bright ink on charcoal cards.
enum CampusAccent {
  academic(Color(0xff225886), Color(0xff90caff)),
  placement(Color(0xff146346), Color(0xff72dba6)),
  announcement(Color(0xff594088), Color(0xffc5bbff)),
  council(Color(0xff803869), Color(0xffe39ddb)),
  gold(AppColors.bronze, AppColors.gold);

  const CampusAccent(this.light, this.dark);
  final Color light, dark;

  Color ink(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  static CampusAccent forRole(String? role) {
    final name = role?.trim().toLowerCase() ?? '';
    if (name.contains('club')) return placement;
    return switch (name) {
      'cr' ||
      'acr' ||
      'class representative (year 1)' ||
      'class representative (cr)' ||
      'assistant class rep (acr)' =>
        academic,
      'tnp representative' ||
      't&p representative' ||
      'tnp' ||
      't&p' =>
        placement,
      'council member' || 'admin' || 'administrator' => council,
      'dr' ||
      'adr' ||
      'department representative (dr)' ||
      'additional department representative (adr)' =>
        announcement,
      'student mentor' || 'mentor' => academic,
      _ => gold,
    };
  }
}
