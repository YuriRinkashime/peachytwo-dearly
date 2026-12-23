import 'dart:io';

// Already pinned in pubspec.lock through Flutter's dependencies.
// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'semver.dart';

final updateServiceProvider = Provider<UpdateService>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 5),
      receiveTimeout: const Duration(seconds: 8),
    ),
  );
  ref.onDispose(() => dio.close(force: true));
  return UpdateService(dio);
});

class AppUpdate {
  const AppUpdate({
    required this.installed,
    required this.latest,
    required this.notes,
    required this.url,
    this.size,
    this.checksum,
  });

  final SemVer installed;
  final SemVer latest;
  final String notes;
  final String url;
  final int? size;
  final String? checksum;
}

class UpdateService {
  UpdateService(
    this._dio, {
    this.cacheDirectory = getTemporaryDirectory,
    this.openFile = OpenFilex.open,
  });

  static const _repo = 'YuriRinkashime/peachytwo-dearly';
  static const _endpoint =
      'https://api.github.com/repos/$_repo/releases/latest';
  final Dio _dio;
  final Future<Directory> Function() cacheDirectory;
  final Future<OpenResult> Function(String path, {String? type}) openFile;

  Future<AppUpdate?> checkForUpdate() async {
    final info = await PackageInfo.fromPlatform();
    final installed = SemVer.tryParse(info.version);
    if (installed == null) throw const FormatException('Invalid local version');
    await _removeInstalledApks(installed);

    final response = await _dio.get<Map<String, dynamic>>(
      _endpoint,
      options: Options(
        headers: {'Accept': 'application/vnd.github+json'},
        validateStatus: (status) => status == 200 || status == 404,
      ),
    );
    if (response.statusCode == 404) return null;
    final release = response.data!;
    if (release['draft'] == true || release['prerelease'] == true) return null;
    final latest = SemVer.tryParse(release['tag_name'] as String);
    if (latest == null || latest.compareTo(installed) <= 0) return null;

    Map<String, dynamic>? apk;
    for (final asset
        in (release['assets'] as List).whereType<Map<String, dynamic>>()) {
      final name = asset['name'];
      final url = asset['browser_download_url'];
      if (name is! String ||
          !name.toLowerCase().endsWith('.apk') ||
          url is! String ||
          !url.startsWith('https://github.com/$_repo/releases/download/')) {
        continue;
      }
      apk ??= asset;
      if (name == 'dearly-v$latest.apk') {
        apk = asset;
        break;
      }
    }
    // The release may already be visible while Actions is building the APK.
    if (apk == null) return null;
    final notes = release['body'] as String? ?? '';
    final digest = apk['digest'] as String?;
    final checksum = digest?.startsWith('sha256:') == true
        ? digest!.substring(7)
        : RegExp(
            r'sha-?256\s*[:=]\s*`?([a-f0-9]{64})\b',
            caseSensitive: false,
          ).firstMatch(notes)?[1];
    return AppUpdate(
      installed: installed,
      latest: latest,
      notes: notes.trim(),
      url: apk['browser_download_url'] as String,
      size: apk['size'] as int?,
      checksum: checksum?.toLowerCase(),
    );
  }

  Future<Directory> _updates() async =>
      Directory('${(await cacheDirectory()).path}/updates');

  Future<void> _removeInstalledApks(SemVer installed) async {
    try {
      final directory = await _updates();
      if (!await directory.exists()) return;
      await for (final entry in directory.list(followLinks: false)) {
        if (entry is! File) continue;
        final name = entry.uri.pathSegments.last;
        if (!name.startsWith('dearly-v') || !name.endsWith('.apk')) continue;
        final version = SemVer.tryParse(name.substring(7, name.length - 4));
        if (version != null && version.compareTo(installed) <= 0) {
          await entry.delete();
        }
      }
    } catch (_) {
      // Cache cleanup is best effort, even when the platform is unavailable.
    }
  }

  Future<void> downloadAndInstall(
    AppUpdate update, {
    required ProgressCallback onProgress,
    required CancelToken cancelToken,
  }) async {
    final directory = await _updates();
    final file = File('${directory.path}/dearly-v${update.latest}.apk');
    await _dio.download(
      update.url,
      file.path,
      cancelToken: cancelToken,
      options: Options(receiveTimeout: const Duration(seconds: 30)),
      onReceiveProgress: (received, total) =>
          onProgress(received, update.size ?? total),
    );
    final length = await file.length();
    final expected = update.checksum;
    if (length == 0 ||
        (update.size != null && length != update.size) ||
        (expected != null &&
            (await sha256.bind(file.openRead()).first).toString() !=
                expected)) {
      await file.delete();
      throw const FormatException('APK verification failed');
    }
    if (cancelToken.isCancelled) return;
    final result = await openFile(
      file.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) throw StateError(result.message);
  }
}
