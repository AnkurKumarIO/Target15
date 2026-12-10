import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/app_release_model.dart';

// ── Providers ─────────────────────────────────────────────────────────────────

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  return const AppUpdateService();
});

/// Holds the latest release if an update is available; null otherwise.
final pendingUpdateProvider = FutureProvider<AppReleaseModel?>((ref) async {
  return ref.watch(appUpdateServiceProvider).checkForUpdate();
});

/// 0.0–1.0 while downloading; null when idle.
final downloadProgressProvider = StateProvider<double?>((ref) => null);

// ── Service ───────────────────────────────────────────────────────────────────

/// GitHub repository that owns the releases.
/// Update this if the repo is ever renamed or transferred.
const _githubRepo = 'AnkurKumarIO/Target15';

class AppUpdateService {
  const AppUpdateService();

  static const _apiUrl =
      'https://api.github.com/repos/$_githubRepo/releases/latest';

  /// Fetches the latest GitHub Release and compares with the installed build
  /// number. Returns the release model if an update is available, null if not.
  Future<AppReleaseModel?> checkForUpdate() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final currentCode = int.tryParse(info.buildNumber) ?? 1;

      final response = await http
          .get(
            Uri.parse(_apiUrl),
            headers: {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final release = AppReleaseModel.fromGitHub(json);

      // No APK asset attached — nothing to install
      if (release.apkUrl.isEmpty) return null;

      // Up to date
      if (release.versionCode <= currentCode) return null;

      return release;
    } catch (_) {
      // Network unavailable or parse error — silently skip the check
      return null;
    }
  }

  /// Downloads the APK to the external cache directory and triggers the
  /// Android system package installer. Reports progress via [onProgress].
  ///
  /// Throws if the download fails or the file cannot be opened.
  Future<void> downloadAndInstall(
    AppReleaseModel release, {
    required void Function(double progress) onProgress,
  }) async {
    final dir = await getExternalCacheDirectories();
    final saveDir = dir?.first ?? await getTemporaryDirectory();
    final filePath =
        '${saveDir.path}/college_buddy_${release.versionName}.apk';
    final file = File(filePath);

    // Stream the download with progress
    final request = http.Request('GET', Uri.parse(release.apkUrl));
    final streamedResponse = await request.send();

    if (streamedResponse.statusCode != 200) {
      throw Exception('Download failed: HTTP ${streamedResponse.statusCode}');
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
