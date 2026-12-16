/// Represents a release from the GitHub Releases API.
///
/// Version comparison uses the integer build number extracted from the tag:
/// tag `v1.0.5+12` → versionCode 12.  If the tag has no `+` suffix the patch
/// segment is used as a fallback (e.g. `v1.2.3` → 3).
class AppReleaseModel {
  const AppReleaseModel({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.releaseNotes,
    required this.isMandatory,
    required this.publishedAt,
    this.installedVersion,
    this.sizeBytes,
  });

  /// Integer build number used for ordering. Parsed from the tag name.
  final int versionCode;

  /// Human-readable version string shown in the dialog (e.g. "1.0.2").
  final String versionName;

  /// Direct download URL of the APK asset attached to the release.
  final String apkUrl;

  /// Release body / changelog — shown in the update dialog.
  final String releaseNotes;

  /// If true the app blocks all navigation until the update is installed.
  /// Encoded in the release body as the line `mandatory: true`.
  final bool isMandatory;

  final DateTime? publishedAt;
  final String? installedVersion;
  final int? sizeBytes;

  /// Parses a GitHub Releases API JSON object.
  ///
  /// Expected shape:
  /// ```json
  /// {
  ///   "tag_name": "v1.0.2+5",
  ///   "name": "College Buddy v1.0.2",
  ///   "body": "- Fix login\nmandatory: true",
  ///   "published_at": "2026-12-09T10:00:00Z",
  ///   "assets": [{ "name": "college-buddy-latest.apk", "browser_download_url": "..." }]
  /// }
  /// ```
  factory AppReleaseModel.fromGitHub(Map<String, dynamic> json,
      {String? installedVersion, String? preferredAssetName}) {
    final tag = (json['tag_name'] as String? ?? '').replaceFirst('v', '');
    final body = (json['body'] as String?) ?? '';

    // Parse versionCode from tag: "1.0.2+5" → 5, "1.0.2" → 2 (patch)
    int versionCode;
    String versionName;
    if (tag.contains('+')) {
      final parts = tag.split('+');
      versionName = parts[0];
      versionCode = int.tryParse(parts[1]) ?? 0;
    } else {
      versionName = tag;
      final segments = tag.split('.');
      versionCode = int.tryParse(segments.last) ?? 0;
    }

    // Parse APK URL from assets list
    int? size;
    String apkUrl = '';
    final assets = json['assets'] as List<dynamic>? ?? [];
    final apkAssets = assets.whereType<Map<String, dynamic>>().where((asset) {
      final name = (asset['name'] as String? ?? '').toLowerCase();
      return name.endsWith('.apk');
    }).toList();
    final preferred = preferredAssetName?.toLowerCase();
    Map<String, dynamic>? selected;
    if (preferred != null) {
      for (final asset in apkAssets) {
        if ((asset['name'] as String? ?? '').toLowerCase() == preferred) {
          selected = asset;
          break;
        }
      }
    }
    for (final asset in [
      if (selected != null) selected,
      ...apkAssets.where((asset) => !identical(asset, selected)),
    ]) {
      final name = (asset['name'] as String? ?? '').toLowerCase();
      if (name.endsWith('.apk')) {
        size = asset['size'] as int?;
        apkUrl = (asset['browser_download_url'] as String?) ?? '';
        break;
      }
    }

    // Check if release is marked mandatory in the release body
    final isMandatory = body.toLowerCase().contains('mandatory: true');

    // Only publish plain changelog bullets. Older releases contained
    // build identifiers and Android installation instructions.
    final technical = RegExp(
      r'https?://|\.apk\b|\bcommit\b|\b[0-9a-f]{7,40}\b|mandatory:|[\x60]|\+\d+\b',
      caseSensitive: false,
    );
    final emoji = RegExp(
      r'[0-9#*]\uFE0F?\u20E3|[\p{Extended_Pictographic}\p{Regional_Indicator}\p{Emoji_Modifier}\uFE0F\u200D]',
      unicode: true,
    );
    final notes = body
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.startsWith('- ') && !technical.hasMatch(line))
        .map((line) => line.substring(2).replaceAll(emoji, '').trim())
        .where((line) => line.isNotEmpty)
        .join('\n');

    return AppReleaseModel(
      versionCode: versionCode,
      versionName: versionName,
      apkUrl: apkUrl,
      releaseNotes: notes,
      isMandatory: isMandatory,
      installedVersion: installedVersion,
      sizeBytes: size,
      publishedAt:
          DateTime.tryParse(json['published_at'] as String? ?? '')?.toLocal(),
    );
  }
}
