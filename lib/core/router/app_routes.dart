abstract final class AppRoutes {
  static const String finishSignIn = '/finish-sign-in';
  static const String login = '/login';
  static const String completeSection = '/complete-section';
  static const String onboarding = '/onboarding';
  static const String profile = '/profile';
  static const String profileView = '/profile-view';
  static const String editProfile = '/profile/edit';
  static const String settings = '/settings';
  static const String clubs = '/clubs';
  static const String clubManage = '/clubs/:id/manage';

  static String clubDashboard(String id) => '/clubs/$id/manage';
  static String clubEntry(List<String> ids) =>
      ids.length == 1 ? clubDashboard(ids.single) : clubs;
  static const String academics = '/academics';
  static const String tnpFeed = '/tnp';
  static const String sportsFeed = '/sports-feed';
  static const String deptNoticesFeed = '/dept-notices';
  static const String mainPage = '/main-page';
  static const String savedItems = '/saved-items';
  static const String lostFound = '/lost-found';
  static const String sports = '/sports';
  static const String communities = '/communities';
  static const String lostFoundCreate = '/lost-found/create';
  static const String postDetail = '/post/:id';
  static const String myPosts = '/my-posts';
  static const String councilApprovals = '/council/approvals';
  static const String councilDashboard = '/council/dashboard';
  static const String councilAdoption = '/council/adoption';
  static const String studentCouncilDirectory = '/student-council';
  static const String attendanceTracker = '/attendance';
  static const String attendanceSubjectDetail = '/attendance/:id';
  static String attendanceSubject(String id) => '/attendance/$id';
  static const String setReminders = '/set-reminders';
  static const String drDashboard = '/dr/dashboard';
  static const String drStudentStats = '/dr/student-stats';
  static const String crSections = '/cr/sections';
  static const String crDashboard = '/cr/dashboard';
  static const String crStudents = '/cr/students';
  static const String mentorDashboard = '/mentor/dashboard';
  static const String commonMentorship = '/mentorship/common';
  static const String mentorship = '/mentorship';
  static const String adminDashboard = '/admin';
  static const String rolePicker = '/role-picker';
  static const String notifications = '/notifications';
  static const String adoptionDashboard = '/adoption';
}
