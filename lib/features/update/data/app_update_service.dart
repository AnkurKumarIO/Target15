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
      final currentCode = int.parse(info.buildNumber);
      final baseCode =
          await _installChannel.invokeMethod<int>('getBaseVersionCode') ??
              currentCode;

      final response = await http.get(
        Uri.parse(_apiUrl),
        headers: {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return availableRelease(json,
          installedVersion: info.version,
          installedCode: currentCode,
          baseCode: baseCode,
          deviceAbi: await _primaryAbi());
    } catch (_) {
      return null;
    }
  }

  // Flutter adds an ABI offset to the Android version code for split APKs.
  // Compare GitHub tags against the original build and stay on the same split
  // so Android never sees a lower version code, even on dual-ABI devices.
  static AppReleaseModel? availableRelease(
    Map<String, dynamic> json, {
    required String installedVersion,
    required int installedCode,
    required int baseCode,
    required String deviceAbi,
  }) {
    final offset = installedCode - baseCode;
    final abi = switch (offset) {
      0 => deviceAbi,
      1000 => 'armeabi-v7a',
      2000 => 'arm64-v8a',
      4000 => 'x86_64',
      _ => null,
    };
    if (abi == null || baseCode <= 0) return null;
    final release = AppReleaseModel.fromGitHub(json,
        installedVersion: installedVersion,
        preferredAssetName: abi == 'universal'
            ? 'college-buddy-latest.apk'
            : 'college-buddy-$abi.apk',
        allowUniversalFallback: offset == 0);
    if (release.apkUrl.isEmpty || release.versionCode <= baseCode) return null;
    return release;
  }

  Future<String> _primaryAbi() async {
    try {
      return await _installChannel.invokeMethod<String>('getPrimaryAbi') ??
          'universal';
    } catch (_) {
      // Older builds do not expose ABI detection and will use the universal APK.
      return 'universal';
    }
  }

  /// Downloads the APK to the app's private internal cache and launches
  /// the system installer via a direct Android Intent (no third-party
  /// library, no storage permissions required).
  Future<void> downloadAndInstall(
    AppReleaseModel release, {
    required void Function(int received, int total) onProgress,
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

    final totalBytes = streamedResponse.contentLength ?? release.sizeBytes ?? 0;
    var receivedBytes = 0;

    final sink = file.openWrite();
    try {
      await for (final chunk in streamedResponse.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        onProgress(receivedBytes, totalBytes);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }

    // Launch the system installer via MainActivity's MethodChannel.
    // On Android 8+ this checks canRequestPackageInstalls() first —
    // if not granted it opens the system Settings page for the user,
    // then resumes the install on return.
    await _installChannel.invokeMethod('installApk', {'path': filePath});
  }
}
