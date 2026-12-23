import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dearly/core/updater/update_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';

const _repo = 'YuriRinkashime/peachytwo-dearly';
const _url = 'https://github.com/$_repo/releases/download/v0.1.1';
const _hash =
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';

Map<String, dynamic> _asset(String name) => {
  'name': name,
  'browser_download_url': '$_url/$name',
  'size': 3,
  'digest': 'sha256:$_hash',
};

class _GitHub implements HttpClientAdapter {
  int status = 200;
  String download = 'abc';
  final extraFiles = <String, String>{};
  final release = <String, dynamic>{
    'tag_name': 'v0.1.1',
    'body': 'Small fixes',
    'assets': [
      _asset('notes.txt'),
      _asset('other.apk'),
      _asset('dearly-v0.1.1.apk'),
    ],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.uri.host == 'api.github.com') {
      expect(
        options.path,
        'https://api.github.com/repos/$_repo/releases/latest',
      );
      expect(options.headers['Accept'], 'application/vnd.github+json');
      return ResponseBody.fromString(
        jsonEncode(release),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (extraFiles.containsKey(options.path)) {
      return ResponseBody.fromString(extraFiles[options.path]!, 200);
    }
    expect(options.path, endsWith('.apk'));
    return ResponseBody.fromString(download, 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory cache;
  late _GitHub github;
  late UpdateService service;
  late List<String> opened;

  setUp(() async {
    PackageInfo.setMockInitialValues(
      appName: 'Peachytwo Dearly',
      packageName: 'com.yuri.dearly',
      version: '0.1.0+42',
      buildNumber: '42',
      buildSignature: '',
    );
    cache = await Directory.systemTemp.createTemp('dearly-update-');
    github = _GitHub();
    opened = [];
    final dio = Dio()..httpClientAdapter = github;
    service = UpdateService(
      dio,
      cacheDirectory: () async => cache,
      openFile: (path, {type}) async {
        expect(type, 'application/vnd.android.package-archive');
        opened.add(path);
        return OpenResult();
      },
    );
    addTearDown(() async {
      dio.close();
      await cache.delete(recursive: true);
    });
  });

  test(
    'prefers the versioned APK, verifies it and opens the cached file',
    () async {
      final update = (await service.checkForUpdate())!;
      expect(update.notes, 'Small fixes');
      expect(update.url, '$_url/dearly-v0.1.1.apk');
      final progress = <(int, int)>[];
      await service.downloadAndInstall(
        update,
        cancelToken: CancelToken(),
        onProgress: (received, total) => progress.add((received, total)),
      );
      expect(progress.last, (3, 3));
      expect(opened.single, endsWith('/updates/dearly-v0.1.1.apk'));
      expect(await File(opened.single).readAsString(), 'abc');
    },
  );

  test('falls back to first APK and release notes checksum', () async {
    github.release['assets'] = [
      _asset('first.apk')..remove('digest'),
      _asset('second.apk'),
    ];
    github.release['body'] = 'SHA-256: `$_hash`';
    final update = (await service.checkForUpdate())!;
    expect(update.url, '$_url/first.apk');
    expect(update.checksum, _hash);
  });

  test('404 is normal, rate limiting is a retryable error', () async {
    github.status = 404;
    expect(await service.checkForUpdate(), isNull);
    github.status = 403;
    await expectLater(service.checkForUpdate(), throwsA(isA<DioException>()));
  });

  test('skips unstable, old, equal and incomplete releases', () async {
    for (final change in [
      {'prerelease': true},
      {'draft': true},
      {'tag_name': 'v1.0.0-beta'},
      {'tag_name': 'v0.1.0'},
      {'tag_name': 'v0.0.9'},
      {
        'assets': [_asset('notes.txt')],
      },
      {
        'assets': [
          _asset('other.apk')
            ..['browser_download_url'] = 'https://example.org/app.apk',
        ],
      },
    ]) {
      final original = Map.of(github.release);
      github.release.addAll(change);
      expect(await service.checkForUpdate(), isNull);
      github.release
        ..clear()
        ..addAll(original);
    }
  });

  for (final data in ['', 'ab', 'bad']) {
    test(
      'rejects empty, truncated or corrupt APK "$data" before install',
      () async {
        github.download = data;
        final update = (await service.checkForUpdate())!;
        await expectLater(
          service.downloadAndInstall(
            update,
            cancelToken: CancelToken(),
            onProgress: (_, _) {},
          ),
          throwsFormatException,
        );
        expect(opened, isEmpty);
        expect(
          await File('${cache.path}/updates/dearly-v0.1.1.apk').exists(),
          isFalse,
        );
      },
    );
  }

  test(
    'cleans only already installed updater APKs, even when offline',
    () async {
      final dir = await Directory('${cache.path}/updates').create();
      for (final name in [
        'dearly-v0.1.0.apk',
        'dearly-v0.0.9.apk',
        'dearly-v0.2.0.apk',
        'other.apk',
      ]) {
        await File('${dir.path}/$name').create();
      }
      github.status = 503;
      await expectLater(service.checkForUpdate(), throwsA(isA<DioException>()));
      expect(
        await dir.list().map((file) => file.uri.pathSegments.last).toList(),
        unorderedEquals(['dearly-v0.2.0.apk', 'other.apk']),
      );
    },
  );

  group('release.yml & release-please alignment', () {
    test('matches vX.Y.Z tag and dearly-vX.Y.Z.apk asset', () async {
      const tagUrl = 'https://github.com/$_repo/releases/download/v0.3.1';
      github.release
        ..['tag_name'] = 'v0.3.1'
        ..['body'] = 'Welcome intro & root updater'
        ..['assets'] = [
          {
            'name': 'dearly-v0.3.1.apk',
            'browser_download_url': '$tagUrl/dearly-v0.3.1.apk',
            'size': 3,
            'digest': 'sha256:$_hash',
          },
        ];

      final update = (await service.checkForUpdate())!;
      expect(update.latest.toString(), '0.3.1');
      expect(update.url, '$tagUrl/dearly-v0.3.1.apk');
      expect(update.checksum, _hash);
    });

    test('rejects tags not strictly matching vX.Y.Z', () async {
      for (final badTag in ['0.3.1', 'v0.3.1+1', 'dearly-v0.3.1']) {
        github.release['tag_name'] = badTag;
        expect(await service.checkForUpdate(), isNull);
      }
    });

    test('resolves companion .sha256 asset when digest and body omit hash', () async {
      const tagUrl = 'https://github.com/$_repo/releases/download/v0.3.1';
      const shaUrl = '$tagUrl/dearly-v0.3.1.apk.sha256';
      github.release
        ..['tag_name'] = 'v0.3.1'
        ..['body'] = 'Release notes without inline hash'
        ..['assets'] = [
          {
            'name': 'dearly-v0.3.1.apk',
            'browser_download_url': '$tagUrl/dearly-v0.3.1.apk',
            'size': 3,
          },
          {
            'name': 'dearly-v0.3.1.apk.sha256',
            'browser_download_url': shaUrl,
            'size': 86,
          },
        ];
      github.extraFiles[shaUrl] = '$_hash  dearly-v0.3.1.apk\n';

      final update = (await service.checkForUpdate())!;
      expect(update.checksum, _hash);

      await service.downloadAndInstall(
        update,
        cancelToken: CancelToken(),
        onProgress: (_, _) {},
      );
      expect(opened.single, endsWith('/updates/dearly-v0.3.1.apk'));
    });

    test('parseSha256Asset supports multi-file sha256sum and bare hex', () {
      const otherHash =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      expect(
        UpdateService.parseSha256Asset(
          '$otherHash  other.apk\n$_hash *dearly-v0.3.1.apk\n',
          fileName: 'dearly-v0.3.1.apk',
        ),
        _hash,
      );
      expect(
        UpdateService.parseSha256Asset('  $_hash  '),
        _hash,
      );
      expect(UpdateService.parseSha256Asset('not-a-hash'), isNull);
    });
  });
}
