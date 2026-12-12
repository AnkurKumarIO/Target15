import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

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

  /// Downloads the APK to the app's private cache directory and triggers the
  /// Android system package installer.
  ///
  /// On Android 8+ (API 26+) the user must have granted "Install unknown apps"
  /// for this app. This method requests that permission first and throws a
  /// clear message if it is denied so the UI can surface it.
  Future<void> downloadAndInstall(
    AppReleaseModel release, {
    required void Function(double progress) onProgress,
  }) async {
    // ── 1. Ensure "Install unknown apps" permission (Android 8+) ──────────
    if (Platform.isAndroid) {
      final status = await Permission.requestInstallPackages.status;
      if (!status.isGranted) {
        // Opens the system Settings screen for this app where the user
        // can toggle "Allow from this source".
        final result = await Permission.requestInstallPackages.request();
        if (!result.isGranted) {
          throw Exception(
            'Please enable "Install unknown apps" for College Buddy in '
            'Settings → Apps → College Buddy → Install unknown apps, '
            'then tap Update Now again.',
          );
        }
      }
    }

    // ── 2. Download to private internal cache (no storage permission needed) ─
    final saveDir = await getTemporaryDirectory();
    final filePath = '${saveDir.path}/college_buddy_update.apk';
    final file = File(filePath);

    // Remove any stale partial download
    if (await file.exists()) await file.delete();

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

    // ── 3. Launch the system installer via open_filex ──────────────────────
    // open_filex internally uses its own FileProvider authority
    // (<packageId>.fileProvider.com.crazecoder.openfile) which covers
    // cache-path, so no extra FileProvider setup is needed.
    final result = await OpenFilex.open(
      filePath,
      type: 'application/vnd.android.package-archive',
    );

    if (result.type != ResultType.done) {
      throw Exception('Could not open installer: ${result.message}');
    }
  }
}
