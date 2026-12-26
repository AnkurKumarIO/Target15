enum AppNotificationType {
  match,
  postApproved,
  postRejected,
  eventUpdated,
  adminAnnouncement,
  general;

  static AppNotificationType fromString(String value) {
    switch (value.toLowerCase()) {
      case 'admin_announcement':
        return AppNotificationType.adminAnnouncement;
      case 'post_approved':
      case 'postapproved':
        return AppNotificationType.postApproved;
      case 'post_rejected':
      case 'postrejected':
        return AppNotificationType.postRejected;
      case 'event_updated':
      case 'eventupdated':
        return AppNotificationType.eventUpdated;
      case 'lost_found_match':
      case 'match':
        return AppNotificationType.match;
      default:
        return AppNotificationType.general;
    }
  }

  String toDbValue() {
    switch (this) {
      case AppNotificationType.match:
        return 'match';
      case AppNotificationType.postApproved:
        return 'post_approved';
      case AppNotificationType.postRejected:
        return 'post_rejected';
      case AppNotificationType.eventUpdated:
        return 'event_updated';
      case AppNotificationType.adminAnnouncement:
        return 'admin_announcement';
      case AppNotificationType.general:
        return 'general';
    }
  }
}

typedef LostFoundNotificationType = AppNotificationType;

class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.postId,
    this.targetRoute,
    this.isRead = false,
    this.badgeOnly = false,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final AppNotificationType type;
  final DateTime createdAt;
  final String? postId;
  final String? targetRoute;
  final bool isRead;
  final bool badgeOnly;

  String get effectiveRoute {
    final route = targetRoute;
    if (route != null &&
        (const {
              '/main-page',
              '/my-posts',
              '/lost-found',
              '/clubs',
              '/academics',
              '/dept-notices',
              '/sports',
              '/sports-feed',
              '/tnp',
              '/profile',
              '/cr/sections',
              '/council/dashboard',
              '/mentor/dashboard',
              '/mentorship',
              '/mentorship/common',
            }.contains(route) ||
            RegExp(r'^/(post|clubs)/[a-zA-Z0-9_-]+$').hasMatch(route))) {
      return route;
    }
    switch (type) {
      case AppNotificationType.match:
        return '/lost-found';
      case AppNotificationType.postApproved:
        return postId != null ? '/post/$postId' : '/main-page';
      case AppNotificationType.postRejected:
        return '/my-posts';
      case AppNotificationType.eventUpdated:
        return postId != null ? '/post/$postId' : '/main-page';
      case AppNotificationType.adminAnnouncement:
        return '';
      case AppNotificationType.general:
        return '/main-page';
    }
  }

  factory NotificationModel.fromDatabaseJson(Map<String, dynamic> json) =>
      NotificationModel(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        badgeOnly: !json.containsKey('body'),
        type: AppNotificationType.fromString(
            json['type'] as String? ?? 'general'),
        createdAt: DateTime.parse(json['created_at'] as String),
        postId: json['post_id'] as String?,
        targetRoute: json['target_route'] as String?,
        isRead: json['is_read'] == true || json['read_at'] != null,
      );

  NotificationModel copyWith({
    bool? isRead,
    String? targetRoute,
  }) =>
      NotificationModel(
        id: id,
        userId: userId,
        title: title,
        body: body,
        type: type,
        createdAt: createdAt,
        postId: postId,
        targetRoute: targetRoute ?? this.targetRoute,
        isRead: isRead ?? this.isRead,
        badgeOnly: badgeOnly,
      );
}

final sampleNotifications = <NotificationModel>[
  NotificationModel(
    id: 'sample-notification-1',
    userId: 'sample-user-1',
    title: 'Your item was found',
    body: 'Your item was found',
    type: LostFoundNotificationType.match,
    createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
    postId: 'sample-lost-airpods',
    targetRoute: '/lost-found',
  ),
  NotificationModel(
    id: 'sample-notification-2',
    userId: 'sample-user-1',
    title: 'Your item was found',
    body: 'Your item was found',
    type: LostFoundNotificationType.match,
    createdAt: DateTime.now().subtract(const Duration(hours: 4)),
    postId: 'sample-lost-notebook',
    targetRoute: '/lost-found',
  ),
  NotificationModel(
    id: 'sample-notification-3',
    userId: 'dev-user-001',
    title: 'Post Approved 🎉',
    body:
        'Your post "24-Hour Hackathon" was approved by the Student Council and is now live on the campus feed.',
    type: AppNotificationType.postApproved,
    createdAt: DateTime.now().subtract(const Duration(minutes: 25)),
    postId: 'post-1',
    targetRoute: '/post/post-1',
    isRead: false,
  ),
  NotificationModel(
    id: 'sample-notification-4',
    userId: 'dev-user-001',
    title: 'Submission Needs Changes ⚠️',
    body:
        'Your post "Cultural Night Auditions" was rejected by Council. Reason: Please specify the faculty advisor name and exact venue before submitting.',
    type: AppNotificationType.postRejected,
    createdAt: DateTime.now().subtract(const Duration(hours: 3)),
    postId: 'post-rej-1',
    targetRoute: '/my-posts',
    isRead: false,
  ),
  NotificationModel(
    id: 'sample-notification-5',
    userId: 'dev-user-001',
    title: 'Event Venue Updated 📍',
    body:
        'The venue for "Tech Fest Registration" has been updated to N-Block Foyer.',
    type: AppNotificationType.eventUpdated,
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    postId: 'post-1',
    targetRoute: '/post/post-1',
    isRead: true,
  ),
];
