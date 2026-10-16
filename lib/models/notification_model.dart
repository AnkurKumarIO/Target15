enum LostFoundNotificationType { match }

class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    this.postId,
    this.isRead = false,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final LostFoundNotificationType type;
  final DateTime createdAt;
  final String? postId;
  final bool isRead;

  factory NotificationModel.fromDatabaseJson(Map<String, dynamic> json) =>
      NotificationModel(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        type: LostFoundNotificationType.values.byName(json['type'] as String),
        createdAt: DateTime.parse(json['created_at'] as String),
        postId: json['post_id'] as String?,
        isRead: json['read_at'] != null,
      );

  NotificationModel copyWith({bool? isRead}) => NotificationModel(
        id: id,
        userId: userId,
        title: title,
        body: body,
        type: type,
        createdAt: createdAt,
        postId: postId,
        isRead: isRead ?? this.isRead,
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
  ),
  NotificationModel(
    id: 'sample-notification-2',
    userId: 'sample-user-1',
    title: 'Your item was found',
    body: 'Your item was found',
    type: LostFoundNotificationType.match,
    createdAt: DateTime.now().subtract(const Duration(hours: 4)),
    postId: 'sample-lost-notebook',
  ),
];
