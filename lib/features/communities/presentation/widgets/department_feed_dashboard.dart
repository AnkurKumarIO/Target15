import 'package:college_buddy/core/widgets/content_width.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dashboard_actions.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'dept_switcher_bar.dart';
import 'group_feed.dart';

/// The selected feed supplies both the active department and posting access.
class DepartmentFeedDashboard extends ConsumerWidget {
  const DepartmentFeedDashboard({
    super.key,
    required this.role,
    required this.departmentIds,
    required this.departmentCodes,
    required this.onSelected,
    required this.feed,
    this.viewOnlyHint,
  });

  final String role;
  final List<String> departmentIds;
  final Map<String, String> departmentCodes;
  final ValueChanged<String> onSelected;
  final GroupFeed feed;
  final String? viewOnlyHint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(currentProfileProvider).valueOrNull;
    final code = departmentCodes[feed.scopeId] ??
        (profile?.department?.id == feed.scopeId
            ? profile?.department?.code
            : null);
    final detail = [
      if (code != null && code.isNotEmpty) code,
      if (!feed.canPost) 'View only',
    ].join(' · ');
    final scaler = MediaQuery.textScalerOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final wrapRole = role.length > 12 && (width < 380 || scaler.scale(16) > 19);
    final titleHeight = scaler.scale(16) * (wrapRole ? 2 : 1) * 1.2 +
        (detail.isEmpty ? 0 : scaler.scale(12) * 1.3) +
        8;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight:
            titleHeight < kToolbarHeight ? kToolbarHeight : titleHeight,
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        titleSpacing: 12,
        title: Tooltip(
          message: [
            role,
            if (detail.isNotEmpty) detail,
            if (!feed.canPost && viewOnlyHint != null) viewOnlyHint!,
          ].join('\n'),
          triggerMode: TooltipTriggerMode.tap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(role,
                  maxLines: wrapRole ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                      fontSize: 16, height: 1.2, fontWeight: FontWeight.w700)),
              if (detail.isNotEmpty)
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(detail,
                        style: theme.textTheme.labelMedium?.copyWith(
                            color:
                                AppColors.adaptivePrimary(theme.brightness)))),
            ],
          ),
        ),
        actions: const [DashboardActions()],
      ),
      body: ContentWidth.dashboard(
          child: Column(children: [
        DeptSwitcherBar(
          departmentIds: departmentIds,
          activeDepartmentId: feed.scopeId,
          deptCodeById: departmentCodes,
          onSelected: onSelected,
        ),
        Expanded(child: feed),
      ])),
    );
  }
}
