class PostChangeModel {
  const PostChangeModel({
    required this.id,
    required this.postId,
    required this.field,
    this.oldValue,
    this.newValue,
    this.changedBy,
    this.changedByName,
    required this.changedAt,
  });

  final String id;
  final String postId;
  final String field;
  final String? oldValue;
  final String? newValue;
  final String? changedBy;
  final String? changedByName;
  final DateTime changedAt;

  String get fieldDisplayName {
    switch (field) {
      case 'venue':
        return 'Venue';
      case 'starts_at':
        return 'Start Time';
      case 'ends_at':
        return 'End Time';
      default:
        return field;
    }
  }

  factory PostChangeModel.fromJson(Map<String, dynamic> json) {
    String? changedByName;
    if (json['profiles'] != null && json['profiles'] is Map<String, dynamic>) {
      changedByName = (json['profiles'] as Map<String, dynamic>)['full_name'] as String?;
    }

    return PostChangeModel(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      field: json['field'] as String,
      oldValue: json['old_value'] as String?,
      newValue: json['new_value'] as String?,
      changedBy: json['changed_by'] as String?,
      changedByName: changedByName,
      changedAt: json['changed_at'] != null
          ? DateTime.parse(json['changed_at'] as String)
          : DateTime.now(),
    );
  }
}
