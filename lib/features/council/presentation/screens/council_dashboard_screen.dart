import 'package:college_buddy/features/council/presentation/widgets/institute_destination.dart';
import 'package:college_buddy/features/main_page/presentation/screens/main_feed_tab.dart';
import 'package:college_buddy/core/widgets/campus_design.dart';
import 'package:college_buddy/features/posts/moderation_tab.dart';
import 'package:college_buddy/core/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:college_buddy/core/constants/design_tokens.dart';
import 'package:college_buddy/core/router/app_routes.dart';
import 'package:college_buddy/features/main_page/data/campus_feed_providers.dart';
import 'package:college_buddy/features/main_page/presentation/screens/council_approvals_screen.dart'
    show CouncilApprovalsBody;
import 'package:college_buddy/features/auth/presentation/widgets/sign_out_action.dart';
import 'package:college_buddy/features/roles/presentation/role_provider.dart';
import 'package:college_buddy/features/roles/presentation/widgets/dev_role_switcher.dart';
import 'package:college_buddy/features/roles/presentation/widgets/student_view_button.dart';
import 'package:college_buddy/features/notifications/presentation/notifications_controller.dart';
import 'package:college_buddy/features/profile/presentation/profile_controller.dart';
import 'council_clubs_tab.dart';
import 'council_departments_tab.dart';
import 'council_members_tab.dart';
import 'council_mentors_tab.dart';
import 'council_overview_tab.dart';
import '../widgets/sc_profile_helpers.dart';

class CouncilDashboardScreen extends ConsumerStatefulWidget {
  const CouncilDashboardScreen({super.key});

  @override
  ConsumerState<CouncilDashboardScreen> createState() =>
      _CouncilDashboardScreenState();
}

class _CouncilDashboardScreenState extends ConsumerState<CouncilDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _photoPromptScheduled = false;
  bool _uploadingBannerPhoto = false;

  static const _pages = <InstituteDestination, Widget>{
    InstituteDestination.feed: MainFeedTab(),
    InstituteDestination.approvals: CouncilApprovalsBody(),
    InstituteDestination.departments: CouncilDepartmentsTab(),
    InstituteDestination.mentors: CouncilMentorsTab(),
    InstituteDestination.clubs: CouncilClubsTab(),
    InstituteDestination.members: CouncilMembersTab(),
    InstituteDestination.moderation: ModerationTab(),
  };
  static final _destinations = [InstituteDestination.overview, ..._pages.keys];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _destinations.length, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isStudentView = ref.watch(studentViewModeProvider);
    final rolesState = ref.watch(effectiveUserRolesProvider).asData?.value;
    if (rolesState != null && (isStudentView || !rolesState.isCouncilMember)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.mainPage);
      });
      return const Scaffold(
        body: LoadingView(),
      );
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);

    final profileAsync = ref.watch(currentProfileProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final pendingAsync = ref.watch(pendingApprovalsProvider);
    final pendingCount = pendingAsync.valueOrNull?.length ?? 0;

    final photoOverride = ref.watch(scPhotoUrlOverrideProvider);
    final effectivePhotoUrl = (photoOverride?.trim().isNotEmpty ?? false)
        ? photoOverride
        : rolesState?.scPhotoUrl;
    final needsScPhoto = rolesState != null &&
        !isStudentView &&
        rolesState.isCouncilMember &&
        (effectivePhotoUrl == null || effectivePhotoUrl.trim().isEmpty);

    if (needsScPhoto &&
        !_photoPromptScheduled &&
        !ref.read(scPhotoPromptShownProvider)) {
      _photoPromptScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (ref.read(scPhotoPromptShownProvider)) return;
        ref.read(scPhotoPromptShownProvider.notifier).state = true;
        _showPhotoUploadAlert(rolesState.scPost);
      });
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Student Council',
                style: AppTextStyles.titleLarge
                    .copyWith(fontWeight: FontWeight.w800))),
        actions: [
          // Switch to normal student view
          StudentViewButton(compact: MediaQuery.sizeOf(context).width < 430),

          // Notifications
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text(
                '$unreadCount',
                style:
                    const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              ),
              backgroundColor: colorScheme.error,
              textColor: colorScheme.onError,
              child: Icon(Icons.notifications_outlined, color: textPrimary),
            ),
            onPressed: () => context.push(AppRoutes.notifications),
          ),

          // Sign Out
          const SignOutIconButton(),

          // Profile avatar (shows SC photo + pending dot when photo missing)
          IconButton(
            tooltip: 'Profile',
            icon: profileAsync.maybeWhen(
              data: (profile) => ScAvatar(
                fullName: profile?.fullName ?? 'C',
                photoUrl: effectivePhotoUrl,
                radius: 14,
                showPendingDot: needsScPhoto,
              ),
              orElse: () =>
                  Icon(Icons.account_circle_outlined, color: textPrimary),
            ),
            onPressed: () => context.push(AppRoutes.profileView),
          ),
          const SizedBox(width: 8),
        ],
        bottom: CampusTabs(controller: _tabs, scrollable: true, tabs: [
          for (final destination in _destinations)
            destination.tab(pendingCount),
        ]),
      ),
      body: DevRoleSwitcher(
        child: Column(
          children: [
            if (needsScPhoto)
              _ScPhotoUploadBanner(
                scPost: rolesState.scPost,
                uploading: _uploadingBannerPhoto,
                onUpload: _handleBannerUpload,
              ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  CouncilOverviewTab(
                    destinations: _destinations,
                    pendingCount: pendingAsync.valueOrNull?.length,
                    onSwitchTab: _tabs.animateTo,
                  ),
                  ..._pages.values,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleBannerUpload() async {
    if (_uploadingBannerPhoto) return;
    setState(() => _uploadingBannerPhoto = true);
    try {
      await uploadMyScPhoto(context, ref);
    } finally {
      if (mounted) setState(() => _uploadingBannerPhoto = false);
    }
  }

  Future<void> _showPhotoUploadAlert(String? scPost) async {
    final postText = scPost?.trim();
    final message = (postText != null && postText.isNotEmpty)
        ? 'You have been appointed as $postText in the Student Council. '
            'Students will see your photo and post in the Student Council directory and complaint portal.\n\n'
            'Please upload your profile picture.'
        : 'You are a Student Council member. Please upload your profile picture '
            'so students can recognize you in the Student Council directory and complaint portal.';

    final shouldUpload = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final brightness = Theme.of(dialogCtx).brightness;
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          title: Row(
            children: [
              const Icon(Icons.add_a_photo_outlined, color: AppColors.warning),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Upload Profile Picture',
                  style: TextStyle(
                    color: AppColors.adaptiveTextPrimary(brightness),
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.adaptiveTextSecondary(brightness),
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(
                'Later',
                style: TextStyle(
                  color: AppColors.adaptiveTextSecondary(brightness),
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogCtx, true),
              icon: const Icon(Icons.upload_outlined, size: 16),
              label: const Text('Upload Photo'),
            ),
          ],
        );
      },
    );

    if (shouldUpload == true && mounted) {
      await _handleBannerUpload();
    }
  }
}

class _ScPhotoUploadBanner extends StatelessWidget {
  const _ScPhotoUploadBanner({
    required this.scPost,
    required this.uploading,
    required this.onUpload,
  });

  final String? scPost;
  final bool uploading;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final textPrimary = AppColors.adaptiveTextPrimary(brightness);
    final textSecondary = AppColors.adaptiveTextSecondary(brightness);
    final postLabel = scPost?.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        border: Border(
          bottom: BorderSide(color: AppColors.warning.withValues(alpha: 0.35)),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.add_a_photo_outlined,
              size: 18, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Upload your profile picture',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                Text(
                  postLabel != null && postLabel.isNotEmpty
                      ? 'Required for $postLabel in the SC directory'
                      : 'Required for the Student Council directory',
                  style: TextStyle(fontSize: 11, color: textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: uploading ? null : onUpload,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.warning,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            child: uploading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Upload'),
          ),
        ],
      ),
    );
  }
}
