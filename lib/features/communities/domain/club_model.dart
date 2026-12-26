const clubCategories = [
  'Technical', 'Cultural', 'Literary', 'Sports', 'Creative & Media',
  'Entrepreneurship', 'Social & Community', 'Academic', 'Others',
];

class ClubModel {
  const ClubModel({
    required this.id,
    required this.name,
    this.description,
    this.category = 'Others',
    this.logoUrl,
    this.coverUrl,
    this.instagramUrl,
    required this.status,
    this.createdAt,
    this.headName,
    this.memberCount = 0,
    this.isFollowing = false,
  });

  final String id;
  final String name;
  final String? description;
  final String category;

  bool matches(String query) {
    final text = '$name ${description ?? ''} $category'.toLowerCase();
    return query.toLowerCase().trim().split(RegExp(r'\s+')).every(text.contains);
  }
  final String? logoUrl;
  final String? coverUrl;
  final String? instagramUrl;
  final String status;
  final DateTime? createdAt;
  final String? headName;
  final int memberCount;
  final bool isFollowing;

  bool get hasInstagram =>
      instagramUrl != null && instagramUrl!.trim().isNotEmpty;

  /// Normalizes user-entered Instagram input (`@handle`, `handle`,
  /// `instagram.com/handle`, or full `https://...` URL) into a valid HTTPS URL.
  /// Returns `null` when [rawInput] is blank (allowing the link to be cleared).
  /// Throws [FormatException] if the input is malformed (e.g. contains spaces or
  /// points to a non-Instagram URL).
  static String? normalizeInstagramUrl(String? rawInput) {
    final trimmed = rawInput?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    if (RegExp(r'\s').hasMatch(trimmed)) {
      throw const FormatException('Instagram link cannot contain spaces.');
    }

    if (trimmed.startsWith('@')) {
      final handle = trimmed.substring(1).replaceAll(RegExp(r'^/+|/+$'), '');
      if (handle.isEmpty || handle.contains('/')) {
        throw const FormatException('Enter a valid Instagram handle or URL.');
      }
      return 'https://www.instagram.com/$handle/';
    }

    final hasScheme =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');
    final candidate = hasScheme
        ? trimmed
        : trimmed.toLowerCase().contains('instagram.com') ||
                trimmed.toLowerCase().contains('instagr.am')
            ? 'https://$trimmed'
            : 'https://www.instagram.com/${trimmed.replaceAll(RegExp(r'^/+|/+$'), '')}/';

    final uri = Uri.tryParse(candidate);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) {
      throw const FormatException('Enter a valid Instagram URL or @handle.');
    }
    final host = uri.host.toLowerCase();
    final isInstagramHost = host == 'instagram.com' ||
        host.endsWith('.instagram.com') ||
        host == 'instagr.am' ||
        host.endsWith('.instagr.am');
    if (!isInstagramHost) {
      throw const FormatException(
        'Enter an Instagram profile URL or @handle.',
      );
    }
    return uri.scheme == 'http' ? uri.replace(scheme: 'https').toString() : candidate;
  }

  /// Case-insensitive alphabetical comparator for club names.
  static int compareNames(String a, String b) {
    final trimmedA = a.trim();
    final trimmedB = b.trim();
    final primary = trimmedA.toLowerCase().compareTo(trimmedB.toLowerCase());
    return primary != 0 ? primary : trimmedA.compareTo(trimmedB);
  }

  static const _unset = Object();

  ClubModel copyWith({
    String? description,
    String? logoUrl,
    String? coverUrl,
    Object? instagramUrl = _unset,
    bool? isFollowing,
    int? memberCount,
    String? headName,
  }) {
    return ClubModel(
      id: id,
      name: name,
      category: category,
      description: description ?? this.description,
      logoUrl: logoUrl ?? this.logoUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      instagramUrl: identical(instagramUrl, _unset)
          ? this.instagramUrl
          : instagramUrl as String?,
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
      category: json['category'] as String? ?? 'Others',
      description: json['description'] as String?,
      logoUrl: json['logo_url'] as String?,
      coverUrl: json['cover_url'] as String?,
      instagramUrl: json['instagram_url'] as String?,
      status: (json['status'] as String?) ?? 'active',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      headName: headName,
      memberCount: memberRows.length,
    );
  }
}
