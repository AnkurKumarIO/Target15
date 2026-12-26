import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/council/presentation/widgets/sc_profile_helpers.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'student_view_button.dart';

/// Shared actions for role dashboards. Sign out is available in Profile.
class DashboardActions extends ConsumerWidget {
  const DashboardActions({super.key, this.photoUrl, this.photoPending = false});

  final String? photoUrl;
  final bool photoPending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsCountProvider);
    final name = ref.watch(currentProfileProvider
        .select((profile) => profile.valueOrNull?.fullName?.trim() ?? ''));
    final compact = MediaQuery.sizeOf(context).width <
            (Navigator.canPop(context) ? 460 : 420) ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      StudentViewButton(compact: compact),
      IconButton(
        tooltip: 'Notifications',
        icon: Badge.count(
            count: unread,
            isLabelVisible: unread > 0,
            child: const Icon(Icons.notifications_outlined)),
        onPressed: () => context.push(AppRoutes.notifications),
      ),
      IconButton(
        tooltip: 'My Profile',
        icon: name.isEmpty && photoUrl == null && !photoPending
            ? const Icon(Icons.account_circle_outlined, size: 30)
            : ScAvatar(
                fullName: name,
                photoUrl: photoUrl,
                radius: 16,
                showPendingDot: photoPending),
        onPressed: () => context.push(AppRoutes.profileView),
      ),
      const SizedBox(width: 4),
    ]);
  }
}
