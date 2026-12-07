import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:college_buddy/core/supabase/supabase_client.dart';
import '../domain/app_release_model.dart';

// ── Providers ─────────────────────────────────────────────────────────────────

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  return AppUpdateService(ref.watch(supabaseClientProvider));
});

/// Holds the latest release if an update is available; null otherwise.
final pendingUpdateProvider = FutureProvider<AppReleaseModel?>((ref) async {
  return ref.watch(appUpdateServiceProvider).checkForUpdate();
});

// ── Download progress state ───────────────────────────────────────────────────

/// 0.0–1.0 while downloading; null when idle.
final downloadProgressProvider = StateProvider<double?>((ref) => null);

// ── Service ───────────────────────────────────────────────────────────────────

class AppUpdateService {
  AppUpdateService(this._supabase);

  final SupabaseClient _supabase;

  /// Fetches the latest release from Supabase and compares with the installed
  /// versionCode. Returns the release if an update is available, null if not.
  Future<AppReleaseModel?> checkForUpdate() async {
    // Get the app's current compiled versionCode (from pubspec.yaml build number)
    final info = await PackageInfo.fromPlatform();
    final currentCode = int.tryParse(info.buildNumber) ?? 1;

    final response = await _supabase
        .from('app_releases')
        .select()
        .order('version_code', ascending: false)
        .limit(1)
        .maybeSingle();

    if (response == null) return null;

    final latest = AppReleaseModel.fromJson(response);
    if (latest.versionCode <= currentCode) return null;

    return latest;
  }

  /// Downloads the APK to the external cache directory and triggers the
  /// Android system package installer. Reports progress via [onProgress].
  ///
  /// Throws if the download fails or the file cannot be opened.
  Future<void> downloadAndInstall(
    AppReleaseModel release, {
    required void Function(double progress) onProgress,
  }) async {
    // Save to external cache so FileProvider can expose it to the installer
    final dir = await getExternalCacheDirectories();
    final saveDir = dir?.first ?? await getTemporaryDirectory();
    final filePath = '${saveDir.path}/college_buddy_${release.versionName}.apk';
    final file = File(filePath);

    // Stream the download with progress
    final request = http.Request('GET', Uri.parse(release.apkUrl));
    final streamedResponse = await request.send();

    if (streamedResponse.statusCode != 200) {
      throw Exception(
        'Download failed: HTTP ${streamedResponse.statusCode}',
      );
    }

    final totalBytes = streamedResponse.contentLength ?? 0;
    var receivedBytes = 0;

    final sink = file.openWrite();
    await for (final chunk in streamedResponse.stream) {
      sink.add(chunk);
      receivedBytes += chunk.length;
      if (totalBytes > 0) {
        onProgress(receivedBytes / totalBytes);
      }
    }
    await sink.flush();
    await sink.close();

    // Trigger the Android package installer via open_filex
    final result = await OpenFilex.open(
      filePath,
      type: 'application/vnd.android.package-archive',
    );

    if (result.type != ResultType.done) {
      throw Exception('Could not open installer: ${result.message}');
    }
  }
}
