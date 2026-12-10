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

  final DateTime publishedAt;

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
  factory AppReleaseModel.fromGitHub(Map<String, dynamic> json) {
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
    String apkUrl = '';
    final assets = json['assets'] as List<dynamic>? ?? [];
    for (final asset in assets) {
      final name = (asset['name'] as String? ?? '').toLowerCase();
      if (name.endsWith('.apk')) {
        apkUrl = (asset['browser_download_url'] as String?) ?? '';
        break;
      }
    }

    // Check if release is marked mandatory in the release body
    final isMandatory = body.toLowerCase().contains('mandatory: true');

    // Strip the mandatory marker from the displayed notes
    final notes = body
        .replaceAll(RegExp(r'mandatory:\s*true', caseSensitive: false), '')
        .trim();

    return AppReleaseModel(
      versionCode: versionCode,
      versionName: versionName,
      apkUrl: apkUrl,
      releaseNotes: notes,
      isMandatory: isMandatory,
      publishedAt: DateTime.tryParse(
              (json['published_at'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
