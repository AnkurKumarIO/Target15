import 'comment_model.dart';

enum PostType { lost, found }

enum PostStatus { open, resolved }

class PostModel {
  const PostModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.type,
    required this.title,
    required this.description,
    required this.category,
    required this.location,
    this.contactDetail,
    required this.createdAt,
    this.imageUrls = const [],
    this.status = PostStatus.open,
    this.likedBy = const [],
    this.comments = const [],
    this.matchedPostId,
  });

  final String id;
  final String userId;
  final String userName;
  final PostType type;
  final String title;
  final String description;
  final String category;
  final String location;
  final String? contactDetail;
  final DateTime createdAt;
  final List<String> imageUrls;
  final PostStatus status;
  final List<String> likedBy;
  final List<CommentModel> comments;
  final String? matchedPostId;

  int get likeCount => likedBy.length;
  int get commentCount => comments.length;

  PostModel copyWith({
    PostStatus? status,
    List<String>? imageUrls,
    List<String>? likedBy,
    List<CommentModel>? comments,
    String? matchedPostId,
  }) =>
      PostModel(
        id: id,
        userId: userId,
        userName: userName,
        type: type,
        title: title,
        description: description,
        category: category,
        location: location,
        contactDetail: contactDetail,
        createdAt: createdAt,
        imageUrls: imageUrls ?? this.imageUrls,
        status: status ?? this.status,
        likedBy: likedBy ?? this.likedBy,
        comments: comments ?? this.comments,
        matchedPostId: matchedPostId ?? this.matchedPostId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'userName': userName,
        'type': type.name,
        'title': title,
        'description': description,
        'category': category,
        'location': location,
        'contactDetail': contactDetail,
        'createdAt': createdAt.toIso8601String(),
        'imageUrls': imageUrls,
        'status': status.name,
        'likedBy': likedBy,
        'comments': comments.map((comment) => comment.toJson()).toList(),
        'matchedPostId': matchedPostId,
      };

  Map<String, dynamic> toDatabaseJson() => {
        'user_id': userId,
        'user_name': userName,
        'type': type.name,
        'title': title,
        'description': description,
        'category': category,
        'location': location,
        'contact_detail': contactDetail,
        'image_urls': imageUrls,
        'matched_post_id': matchedPostId,
      };

  factory PostModel.fromDatabaseJson(Map<String, dynamic> json) => PostModel(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        userName: json['user_name'] as String,
        type: PostType.values.byName(json['type'] as String),
        title: json['title'] as String,
        description: json['description'] as String,
        category: json['category'] as String,
        location: json['location'] as String,
        contactDetail: json['contact_detail'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
        imageUrls: List<String>.from(json['image_urls'] as List? ?? const []),
        status: PostStatus.values.byName(json['status'] as String? ?? 'open'),
        matchedPostId: json['matched_post_id'] as String?,
      );

  factory PostModel.fromJson(Map<String, dynamic> json) => PostModel(
        id: json['id'] as String,
        userId: json['userId'] as String,
        userName: json['userName'] as String,
        type: PostType.values.byName(json['type'] as String),
        title: json['title'] as String,
        description: json['description'] as String,
        category: json['category'] as String,
        location: json['location'] as String,
        contactDetail: json['contactDetail'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        imageUrls: List<String>.from(json['imageUrls'] as List? ?? const []),
        status: PostStatus.values.byName(json['status'] as String? ?? 'open'),
        likedBy: List<String>.from(json['likedBy'] as List? ?? const []),
        comments: (json['comments'] as List? ?? const [])
            .map((item) =>
                CommentModel.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
        matchedPostId: json['matchedPostId'] as String?,
      );
}

final samplePosts = <PostModel>[
  PostModel(
    id: 'sample-lost-airpods',
    userId: 'sample-user-1',
    userName: 'Student 24',
    type: PostType.lost,
    title: 'Black AirPods Pro',
    description:
        'Lost the charging case near the reading room yesterday evening.',
    category: 'Electronics',
    location: 'Central Library',
    createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    likedBy: const ['sample-user-2', 'sample-user-3'],
  ),
  PostModel(
    id: 'sample-found-airpods',
    userId: 'sample-user-2',
    userName: 'Student 25',
    type: PostType.found,
    title: 'Found black AirPods case',
    description:
        'Found beside the library entrance. I have handed it to the desk.',
    category: 'Electronics',
    location: 'Central Library entrance',
    createdAt: DateTime.now().subtract(const Duration(hours: 1)),
  ),
  PostModel(
    id: 'sample-found-card',
    userId: 'sample-user-3',
    userName: 'Student 26',
    type: PostType.found,
    title: 'Student ID card',
    description: 'Picked up near the mechanical engineering block.',
    category: 'ID & Cards',
    location: 'Mechanical block',
    createdAt: DateTime.now().subtract(const Duration(hours: 5)),
  ),
  PostModel(
    id: 'sample-lost-notebook',
    userId: 'sample-user-4',
    userName: 'Student 27',
    type: PostType.lost,
    title: 'Blue Data Structures notebook',
    description: 'Has handwritten lecture notes and my name on the first page.',
    category: 'Books & Notes',
    location: 'Lecture Hall Complex',
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
  ),
  PostModel(
    id: 'sample-found-keys',
    userId: 'sample-user-5',
    userName: 'Student 28',
    type: PostType.found,
    title: 'Set of keys with a red tag',
    description: 'Found outside the sports complex reception.',
    category: 'Keys',
    location: 'Sports complex',
    createdAt: DateTime.now().subtract(const Duration(days: 2)),
  ),
];
