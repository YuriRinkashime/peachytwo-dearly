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

  static final _sha256Hex = RegExp(r'^[a-fA-F0-9]{64}$');
  static final _sha256Line = RegExp(
    r'^\s*([a-fA-F0-9]{64})(?:\s+\*?(.+?))?\s*$',
  );

  /// Parses a standard `sha256sum` or bare-hex `.sha256` asset payload.
  static String? parseSha256Asset(String content, {String? fileName}) {
    String? fallback;
    final targetName = fileName?.toLowerCase();
    for (final rawLine in content.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final match = _sha256Line.firstMatch(line);
      if (match == null) continue;
      final hash = match[1]!.toLowerCase();
      final entryName = match[2]?.trim();
      if (entryName != null && entryName.isNotEmpty && targetName != null) {
        final baseName = entryName.split(RegExp(r'[/\\]')).last.toLowerCase();
        if (baseName == targetName) {
          return hash;
        }
      }
      fallback ??= hash;
    }
    return fallback;
  }

  static bool _isAllowedDownloadUrl(String url) =>
      url.startsWith('https://github.com/$_repo/releases/download/');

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
    final release = response.data;
    if (release == null) return null;
    if (release['draft'] == true || release['prerelease'] == true) return null;

    final tagName = release['tag_name'];
    if (tagName is! String) return null;
    final latest = SemVer.tryParse(tagName);
    // Align strictly with release-please / release.yml (`vX.Y.Z` tag format).
    if (latest == null || tagName != 'v$latest') return null;
    if (latest.compareTo(installed) <= 0) return null;

    final rawAssets = release['assets'];
    final assets = rawAssets is List
        ? rawAssets.whereType<Map<String, dynamic>>().toList(growable: false)
        : const <Map<String, dynamic>>[];

    final preferredApkName = 'dearly-v$latest.apk';
    Map<String, dynamic>? apk;
    final sha256Assets = <Map<String, dynamic>>[];

    for (final asset in assets) {
      final name = asset['name'];
      final url = asset['browser_download_url'];
      if (name is! String || url is! String || !_isAllowedDownloadUrl(url)) {
        continue;
      }
      final lower = name.toLowerCase();
      if (lower.endsWith('.apk')) {
        apk ??= asset;
        if (name == preferredApkName) {
          apk = asset;
        }
      } else if (lower.endsWith('.sha256')) {
        sha256Assets.add(asset);
      }
    }
    // The release may already be visible while Actions is building the APK.
    if (apk == null) return null;

    final apkName = apk['name'] as String;
    final notes = release['body'] as String? ?? '';
    final digest = apk['digest'] as String?;
    String? checksum;
    if (digest != null && digest.startsWith('sha256:')) {
      final candidate = digest.substring(7);
      if (_sha256Hex.hasMatch(candidate)) {
        checksum = candidate.toLowerCase();
      }
    }
    checksum ??= RegExp(
      r'sha-?256\s*[:=]\s*`?([a-f0-9]{64})\b',
      caseSensitive: false,
    ).firstMatch(notes)?[1]?.toLowerCase();

    if (checksum == null && sha256Assets.isNotEmpty) {
      final shaAsset = _selectSha256Asset(
        sha256Assets,
        apkName: apkName,
        version: latest,
      );
      if (shaAsset != null) {
        final shaUrl = shaAsset['browser_download_url'] as String;
        final shaResponse = await _dio.get<String>(
          shaUrl,
          options: Options(
            responseType: ResponseType.plain,
            validateStatus: (status) => status == 200,
          ),
        );
        final body = shaResponse.data;
        if (body != null) {
          checksum = parseSha256Asset(body, fileName: apkName);
        }
      }
    }

    return AppUpdate(
      installed: installed,
      latest: latest,
      notes: notes.trim(),
      url: apk['browser_download_url'] as String,
      size: apk['size'] as int?,
      checksum: checksum,
    );
  }

  Map<String, dynamic>? _selectSha256Asset(
    List<Map<String, dynamic>> sha256Assets, {
    required String apkName,
    required SemVer version,
  }) {
    final exactApkSha = '$apkName.sha256'.toLowerCase();
    final versionSha = 'dearly-v$version.sha256'.toLowerCase();
    for (final asset in sha256Assets) {
      if ((asset['name'] as String).toLowerCase() == exactApkSha) {
        return asset;
      }
    }
    for (final asset in sha256Assets) {
      if ((asset['name'] as String).toLowerCase() == versionSha) {
        return asset;
      }
    }
    return sha256Assets.first;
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
    await directory.create(recursive: true);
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
