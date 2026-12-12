import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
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

const _githubRepo = 'AnkurKumarIO/Target15';

// Must match the channel name in MainActivity.kt
const _installChannel = MethodChannel('college_buddy/install_apk');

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

      if (release.apkUrl.isEmpty) return null;
      if (release.versionCode <= currentCode) return null;

      return release;
    } catch (_) {
      return null;
    }
  }

  /// Downloads the APK to the app's private internal cache and launches
  /// the system installer via a direct Android Intent (no third-party
  /// library, no storage permissions required).
  Future<void> downloadAndInstall(
    AppReleaseModel release, {
    required void Function(double progress) onProgress,
  }) async {
    // Save to internal cache — requires zero storage permissions
    final saveDir = await getTemporaryDirectory();
    final filePath = '${saveDir.path}/college_buddy_update.apk';
    final file = File(filePath);

    if (await file.exists()) await file.delete();

    // Stream download with progress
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

    // Launch the system installer via MainActivity's MethodChannel.
    // On Android 8+ this checks canRequestPackageInstalls() first —
    // if not granted it opens the system Settings page for the user,
    // then resumes the install on return.
    try {
      await _installChannel.invokeMethod('installApk', {'path': filePath});
    } on PlatformException catch (e) {
      throw Exception(
        e.code == 'PERMISSION_DENIED'
            ? 'Permission denied. Please allow "Install unknown apps" for College Buddy in Settings, then tap Update Now again.'
            : 'Could not open installer: ${e.message}',
      );
    }
  }
}
