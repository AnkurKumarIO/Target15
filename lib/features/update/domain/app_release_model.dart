/// Represents a row from public.app_releases.
class AppReleaseModel {
  const AppReleaseModel({
    required this.id,
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.releaseNotes,
    required this.isMandatory,
    required this.createdAt,
  });

  final String id;

  /// Integer build number. App compares this against its own versionCode.
  final int versionCode;

  /// Human-readable version string shown in the update dialog (e.g. "1.0.2").
  final String versionName;

  /// Public URL to the APK in Supabase Storage.
  final String apkUrl;

  /// What changed — shown in the dialog so students know what's new.
  final String releaseNotes;

  /// If true the app blocks all navigation until the update is installed.
  final bool isMandatory;

  final DateTime createdAt;

  factory AppReleaseModel.fromJson(Map<String, dynamic> json) {
    return AppReleaseModel(
      id:           json['id']           as String,
      versionCode:  json['version_code'] as int,
      versionName:  json['version_name'] as String,
      apkUrl:       json['apk_url']      as String,
      releaseNotes: (json['release_notes'] as String?) ?? '',
      isMandatory:  (json['is_mandatory'] as bool?) ?? false,
      createdAt:    DateTime.parse(json['created_at'] as String),
    );
  }
}
