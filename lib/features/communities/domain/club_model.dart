class ClubModel {
  const ClubModel({
    required this.id,
    required this.name,
    this.description,
    this.logoUrl,
    this.coverUrl,
    required this.status,
    this.createdAt,
    this.headName,
    this.memberCount = 0,
    this.isFollowing = false,
  });

  final String id;
  final String name;
  final String? description;
  final String? logoUrl;
  final String? coverUrl;
  final String status;
  final DateTime? createdAt;
  final String? headName;
  final int memberCount;
  final bool isFollowing;

  /// Case-insensitive alphabetical comparator for club names.
  static int compareNames(String a, String b) {
    final trimmedA = a.trim();
    final trimmedB = b.trim();
    final primary = trimmedA.toLowerCase().compareTo(trimmedB.toLowerCase());
    return primary != 0 ? primary : trimmedA.compareTo(trimmedB);
  }

  ClubModel copyWith({
    String? description,
    String? logoUrl,
    String? coverUrl,
    bool? isFollowing,
    int? memberCount,
    String? headName,
  }) {
    return ClubModel(
      id: id,
      name: name,
      description: description ?? this.description,
      logoUrl: logoUrl ?? this.logoUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      status: status,
      createdAt: createdAt,
      headName: headName ?? this.headName,
      memberCount: memberCount ?? this.memberCount,
      isFollowing: isFollowing ?? this.isFollowing,
    );
  }

  factory ClubModel.fromJson(Map<String, dynamic> json) {
    // club_members rows joined from the query — may include head + other members.
    final memberRows =
        (json['club_members'] as List<dynamic>?)?.cast<Map<String, dynamic>>() ??
            const [];

    // Extract the head's full_name from the first row whose role == 'head'.
    String? headName;
    for (final row in memberRows) {
      if ((row['role'] as String?) == 'head') {
        final profile = row['profiles'] as Map<String, dynamic>?;
        headName = profile?['full_name'] as String?;
        break;
      }
    }

    return ClubModel(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      logoUrl: json['logo_url'] as String?,
      coverUrl: json['cover_url'] as String?,
      status: (json['status'] as String?) ?? 'active',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      headName: headName,
      memberCount: memberRows.length,
    );
  }
}
