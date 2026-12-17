import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/google_sign_in.dart';
import '../../features/auth/presentation/screens/finish_sign_in_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/otp_screen.dart';
import '../../features/auth/presentation/screens/create_password_screen.dart';
import '../../features/communities/presentation/screens/clubs_screen.dart';
import '../../features/communities/presentation/screens/club_detail_screen.dart';
import '../../features/communities/presentation/screens/manage_club_screen.dart';
import '../../features/communities/presentation/screens/academics_screen.dart';
import '../../features/communities/presentation/screens/sports_screen.dart';
import '../../features/communities/presentation/screens/tnp_feed_screen.dart';
import '../../features/communities/presentation/screens/sports_feed_screen.dart';
import '../../features/communities/presentation/screens/dept_notices_feed_screen.dart';
import '../../features/main_page/presentation/screens/main_page_placeholder.dart';
import '../../features/main_page/presentation/screens/event_detail_screen.dart';
import '../../features/main_page/presentation/screens/my_posts_screen.dart';
import '../../features/main_page/presentation/screens/council_approvals_screen.dart';
import '../../screens/lf/create_post_screen.dart';
import '../../screens/lf/feed_screen.dart';
import '../../features/adoption/presentation/screens/adoption_dashboard_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/profile/domain/profile_model.dart';
import '../../features/profile/presentation/profile_controller.dart';
import '../../features/profile/presentation/screens/onboarding_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/roles/presentation/role_provider.dart';
import '../../features/shell/presentation/screens/app_shell.dart';
import '../../features/shell/presentation/screens/settings_screen.dart';
import '../../features/council/presentation/screens/council_dashboard_screen.dart';
import '../../features/council/presentation/screens/council_adoption_screen.dart';
import '../../features/council/presentation/screens/student_council_directory_screen.dart';
import '../../features/attendance/presentation/screens/attendance_tracker_screen.dart';
import '../../features/attendance/presentation/screens/subject_attendance_calendar_screen.dart';
import '../../features/study_buddy/presentation/screens/set_reminders_screen.dart';
import '../../features/dr/presentation/screens/dr_dashboard_screen.dart';
import '../../features/dr/presentation/screens/dept_student_statistics_screen.dart';
import '../../features/cr/presentation/screens/cr_dashboard_screen.dart';
import '../../features/cr/presentation/widgets/dept_year_students_view.dart';
import '../../features/mentor/presentation/screens/mentor_dashboard_screen.dart';
import '../../features/mentor/presentation/screens/mentorship_screen.dart';
import '../../features/roles/presentation/screens/role_picker_screen.dart';
import '../../features/admin/presentation/screens/admin_dashboard_screen.dart';
import '../supabase/supabase_client.dart';
import '../widgets/error_view.dart';
import 'app_routes.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  final refreshNotifier = _RouterRefreshNotifier(
    ref,
    supabase.auth.onAuthStateChange,
  );
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: GoogleSignIn.hasGoogleIdentity(supabase.auth.currentUser)
        ? AppRoutes.finishSignIn
        : AppRoutes.mainPage,
    debugLogDiagnostics: false,
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: ErrorView(
          title: 'Page unavailable',
          message: 'This link is invalid or no longer available.',
          retryLabel: 'Go to home',
          onRetry: () => context.go(AppRoutes.mainPage),
        ),
      ),
    ),
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authRepo = ref.read(authRepositoryProvider);
      final user = authRepo.currentUser;
      final isLoggedIn = user != null;
      final currentLoc = state.uri.path;

      // Auth-related routes
      final isAuthRoute =
          currentLoc == AppRoutes.login || currentLoc == AppRoutes.otp;
      final isCreatePasswordRoute = currentLoc == AppRoutes.createPassword;

      // 1. Not logged in -> redirect to login (unless already on auth route)
      if (!isLoggedIn) {
        // Clear role choice and view modes so picker shows fresh on next login
        ref.read(activeDashboardProvider.notifier).state = null;
        ref.read(clubHeadViewModeProvider.notifier).state = false;
        ref.read(activeClubRoleTypeProvider.notifier).state = '';
        return isAuthRoute ? null : AppRoutes.login;
      }

      final google = GoogleSignIn.hasGoogleIdentity(user);
      final finishing = currentLoc == AppRoutes.finishSignIn;
      if (google && !GoogleSignIn.collegeEmail(user.email)) {
        return finishing ? null : AppRoutes.finishSignIn;
      }
      // Google accounts do not need a separate College Buddy password.
      if (!google && !authRepo.hasPassword) {
        if (isCreatePasswordRoute) return null;
        return AppRoutes.createPassword;
      }

      // A new account can verify email before its profile and roles are ready.
      final profileAsync = ref.read(currentProfileProvider);
      final rolesAsync = ref.read(effectiveUserRolesProvider);
      final rolesState = rolesAsync.asData?.value;

      // Wait for this user's profile before choosing a destination. The
      // callback and the auth-state event can arrive in either order.
      if (isAuthRoute || isCreatePasswordRoute || finishing) {
        if (google) {
          final profile = profileAsync.asData?.value;
          if (profile == null || profile.id != user.id) {
            return finishing ? null : AppRoutes.finishSignIn;
          }
          if (!profile.isOnboarded) return AppRoutes.onboarding;
          if (rolesState == null) {
            return finishing ? null : AppRoutes.finishSignIn;
          }
        }
        if (rolesState == null &&
            (rolesAsync.isLoading || rolesAsync.hasError)) {
          return null;
        }
        if (rolesState != null) {
          // Admin always goes straight to admin console — no picker
          if (rolesState.isAdmin) return AppRoutes.adminDashboard;

          // Check if user holds multiple dashboard-worthy roles
          final hasMultiple = ref.read(hasMultipleDashboardsProvider);
          final chosenDashboard = ref.read(activeDashboardProvider);

          if (hasMultiple && chosenDashboard == null) {
            // Multiple roles, no choice made yet — show role picker
            return AppRoutes.rolePicker;
          }

          // Single elevated role — go directly
          if (chosenDashboard != null) return chosenDashboard;
          if (rolesState.isCouncilMember) return AppRoutes.councilDashboard;
          if (rolesState.isDeptCouncilLead) return AppRoutes.drDashboard;
          if (rolesState.isCr) return AppRoutes.crDashboard;
          if (rolesState.isStudentMentor) return AppRoutes.mentorDashboard;
          if (rolesState.managedClubIds.isNotEmpty) {
            ref.read(activeClubRoleTypeProvider.notifier).state =
                rolesState.isClubHeadAnywhere ? 'head' : 'core';
            ref.read(clubHeadViewModeProvider.notifier).state = true;
            return AppRoutes.clubEntry(rolesState.managedClubIds);
          }
        }
        return AppRoutes.mainPage;
      }

      // 4. Check onboarding completion
      final profile = profileAsync.valueOrNull;
      if (profile != null && !profile.isOnboarded) {
        if (currentLoc != AppRoutes.onboarding) {
          return AppRoutes.onboarding;
        }
        return null;
      }

      // 5. Onboarded user cannot re-enter onboarding or edit profile -> redirect
      if (profile != null && profile.isOnboarded) {
        if (currentLoc == AppRoutes.onboarding) {
          return AppRoutes.mainPage;
        }
        if (currentLoc == AppRoutes.editProfile) {
          return AppRoutes.profile;
        }
      }

      // 6. Route-level role guards
      //    Roles may still be loading (null) right after login — allow
      //    navigation to proceed in that case; each screen handles its own
      //    empty state. We only redirect when we have confirmed role data
      //    and the user definitively lacks permission.
      if (rolesState != null) {
        // /admin — admin only. SC members cannot access admin console.
        if (currentLoc == AppRoutes.adminDashboard && !rolesState.isAdmin) {
          return AppRoutes.mainPage;
        }

        // /council/dashboard — SC only. Admin has their own dashboard.
        if (currentLoc == AppRoutes.councilDashboard &&
            (!rolesState.isCouncilMember || rolesState.isAdmin)) {
          return rolesState.isAdmin
              ? AppRoutes.adminDashboard
              : AppRoutes.mainPage;
        }

        // /council/approvals — SC only. Admin does not review campus posts.
        if (currentLoc == AppRoutes.councilApprovals &&
            (!rolesState.isCouncilMember || rolesState.isAdmin)) {
          return rolesState.isAdmin
              ? AppRoutes.adminDashboard
              : AppRoutes.mainPage;
        }

        // /council/adoption — SC and admin only.
        if (currentLoc == AppRoutes.councilAdoption &&
            !rolesState.isCouncilMember &&
            !rolesState.isAdmin) {
          return AppRoutes.mainPage;
        }

        // /adoption — DR/ADR, CR, and admin only. SC does not track adoption.
        if (currentLoc == AppRoutes.adoptionDashboard &&
            !rolesState.canTrackAdoption) {
          return AppRoutes.mainPage;
        }

        // /role-picker — only for multi-role users who haven't chosen yet.
        // If a single-role user somehow lands here, redirect them home.
        if (currentLoc == AppRoutes.rolePicker) {
          final hasMultiple = ref.read(hasMultipleDashboardsProvider);
          if (!hasMultiple) return AppRoutes.mainPage;
        }

        // /dr/dashboard and /dr/student-stats — Department Representatives (DR / ADR) only.
        if ((currentLoc == AppRoutes.drDashboard ||
                currentLoc == AppRoutes.drStudentStats) &&
            !rolesState.isDeptCouncilLead) {
          return AppRoutes.mainPage;
        }

        // /cr/dashboard and /cr/students — Class Representatives only.
        // Admin and SC cannot access CR dashboard.
        if ((currentLoc == AppRoutes.crDashboard ||
                currentLoc == AppRoutes.crStudents) &&
            !rolesState.isCr) {
          return AppRoutes.mainPage;
        }

        // /mentor/dashboard — Student Mentors (or Admin) only.
        if (currentLoc == AppRoutes.mentorDashboard &&
            !rolesState.isStudentMentor &&
            !rolesState.isAdmin) {
          return AppRoutes.mainPage;
        }

        // /dept-notices — Department Council members (or leads/admin).
        if (currentLoc == AppRoutes.deptNoticesFeed &&
            !rolesState.canOpenDeptNoticesDashboard &&
            !rolesState.isDeptCouncilLead &&
            !rolesState.isAdmin) {
          return AppRoutes.mainPage;
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.finishSignIn,
        builder: (context, state) => const FinishSignInScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.otp,
        builder: (context, state) {
          final email = state.uri.queryParameters['email'] ?? '';
          return OtpScreen(
              email: email,
              recovery: state.uri.queryParameters['recovery'] == 'true');
        },
      ),
      GoRoute(
        path: AppRoutes.createPassword,
        builder: (context, state) => const CreatePasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.profileView,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        redirect: (context, state) => AppRoutes.profile,
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.lostFound,
        builder: (context, state) => const LostFoundFeedScreen(),
      ),
      GoRoute(
        path: AppRoutes.lostFoundCreate,
        builder: (context, state) => const CreateLostFoundPostScreen(),
      ),
      GoRoute(
        path: AppRoutes.postDetail,
        builder: (context, state) {
          final postId = state.pathParameters['id'] ?? '';
          return EventDetailScreen(
            postId: postId,
            allowModeration: state.extra == true,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.myPosts,
        builder: (context, state) => const MyPostsScreen(),
      ),
      GoRoute(
        path: AppRoutes.councilApprovals,
        builder: (context, state) => const CouncilApprovalsScreen(),
      ),
      GoRoute(
        path: AppRoutes.councilDashboard,
        builder: (context, state) => const CouncilDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.drDashboard,
        builder: (context, state) => const DrDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.drStudentStats,
        builder: (context, state) => const DeptStudentStatisticsScreen(),
      ),
      GoRoute(
        path: AppRoutes.crDashboard,
        builder: (context, state) => const CrDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.crStudents,
        builder: (context, state) => const DeptYearStudentsScreen(),
      ),
      GoRoute(
        path: AppRoutes.mentorDashboard,
        builder: (context, state) => const MentorDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.mentorship,
        builder: (context, state) => const MentorshipScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminDashboard,
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.rolePicker,
        builder: (context, state) => const RolePickerScreen(),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: AppRoutes.adoptionDashboard,
        builder: (context, state) => const AdoptionDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.tnpFeed,
        builder: (context, state) => const TnpFeedScreen(),
      ),
      GoRoute(
        path: AppRoutes.councilAdoption,
        builder: (context, state) => const CouncilAdoptionScreen(),
      ),
      GoRoute(
        path: AppRoutes.studentCouncilDirectory,
        builder: (context, state) => const StudentCouncilDirectoryScreen(),
      ),
      GoRoute(
        path: AppRoutes.attendanceTracker,
        builder: (context, state) => const AttendanceTrackerScreen(),
      ),
      GoRoute(
        path: AppRoutes.setReminders,
        builder: (context, state) => const SetRemindersScreen(),
      ),
      GoRoute(
        path: AppRoutes.attendanceSubjectDetail,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return SubjectAttendanceCalendarScreen(subjectId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.sportsFeed,
        builder: (context, state) => const SportsFeedScreen(),
      ),
      GoRoute(
        path: AppRoutes.deptNoticesFeed,
        builder: (context, state) => const DeptNoticesFeedScreen(),
      ),
      // Keep the management dashboard outside the student tab shell.
      GoRoute(
        path: AppRoutes.clubManage,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ManageClubScreen(key: ValueKey(id), clubId: id);
        },
      ),
      // 5-tab Bottom Navigation Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.clubs,
                builder: (context, state) => const ClubsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) {
                      final clubId = state.pathParameters['id'] ?? '';
                      return ClubDetailScreen(clubId: clubId);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.academics,
                builder: (context, state) {
                  final tab = state.uri.queryParameters['tab'];
                  final initialIndex = tab == 'dept'
                      ? 1
                      : tab == 'tnp'
                          ? 2
                          : 0;
                  return AcademicsScreen(initialTabIndex: initialIndex);
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.mainPage,
                builder: (context, state) => const MainPagePlaceholder(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.sports,
                builder: (context, state) {
                  final tab = state.uri.queryParameters['tab'];
                  final initialIndex = tab == 'intramural' ? 1 : 0;
                  return SportsScreen(initialTabIndex: initialIndex);
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) =>
                    const ProfileScreen(embeddedInShell: true),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Listenable adapter that triggers GoRouter redirects without recreating the router.
class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref, Stream<dynamic> authStream) {
    _authSubscription = authStream.listen(
      (_) => notifyListeners(),
      // A failed auth request must not terminate routing or escape the stream.
      onError: (Object _) => notifyListeners(),
    );
    ref.listen<String?>(activeDashboardProvider, (_, __) => notifyListeners());
    ref.listen<AsyncValue<ProfileModel?>>(
      currentProfileProvider,
      (prev, next) {
        if (prev?.valueOrNull?.id != next.valueOrNull?.id ||
            prev?.valueOrNull?.isOnboarded != next.valueOrNull?.isOnboarded) {
          notifyListeners();
        }
      },
    );
    ref.listen<AsyncValue<UserRolesState>>(
      effectiveUserRolesProvider,
      (_, __) => notifyListeners(),
    );
    ref.listen<bool>(studentViewModeProvider, (_, __) => notifyListeners());
    ref.listen<bool>(clubHeadViewModeProvider, (_, __) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _authSubscription;

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }
}

/// Listenable adapter converting Stream into ChangeNotifier for GoRouter
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen(
          (dynamic _) => notifyListeners(),
        );
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
