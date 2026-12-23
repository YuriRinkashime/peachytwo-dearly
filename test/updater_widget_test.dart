import 'dart:async';

import 'package:dearly/core/updater/semver.dart';
import 'package:dearly/core/updater/update_service.dart';
import 'package:dearly/core/updater/update_sheet.dart';
import 'package:dearly/features/home/home_placeholder_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

const update = AppUpdate(
  installed: SemVer(0, 1, 0),
  latest: SemVer(0, 1, 1),
  notes: 'A little polish',
  url: 'https://example.org/dearly-v0.1.1.apk',
);

class _Service extends UpdateService {
  _Service(this.check) : super(Dio());
  final Future<AppUpdate?> Function() check;
  int calls = 0;
  CancelToken? token;

  @override
  Future<AppUpdate?> checkForUpdate() {
    calls++;
    return check();
  }

  @override
  Future<void> downloadAndInstall(
    AppUpdate update, {
    required ProgressCallback onProgress,
    required CancelToken cancelToken,
  }) async {
    token = cancelToken;
    onProgress(50, 100);
    await cancelToken.whenCancel;
  }
}

Future<void> _launch(WidgetTester tester, _Service service) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [updateServiceProvider.overrideWithValue(service)],
      child: const MaterialApp(home: HomePlaceholderScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('tap during silent check shares the request and gives feedback', (
    tester,
  ) async {
    final pending = Completer<AppUpdate?>();
    final service = _Service(() => pending.future);
    await _launch(tester, service);
    expect(service.calls, 1);
    await tester.tap(find.text('Check for Updates'));
    await tester.pump();
    expect(find.text('Checking…'), findsOneWidget);
    pending.complete(null);
    await tester.pumpAndSettle();
    expect(service.calls, 1);
    expect(find.textContaining('all caught up'), findsOneWidget);
  });

  testWidgets('check errors stay silent until a manual retry', (tester) async {
    final service = _Service(() async => throw StateError('Offline'));
    await _launch(tester, service);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.text('Check for Updates'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Couldn’t check'), findsOneWidget);
    expect(service.calls, 2);
  });

  testWidgets(
    'launch shows update, Later dismisses, manual download can be cancelled',
    (tester) async {
      final service = _Service(() async => update);
      await _launch(tester, service);
      expect(find.text('v0.1.0 → v0.1.1'), findsOneWidget);
      expect(find.text(update.notes), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateSheet), findsNothing);
      expect(service.token, isNull);
      await tester.tap(find.text('Check for Updates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update Now'));
      await tester.pumpAndSettle();
      expect(find.text('Downloading 50%'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        0.5,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.token!.isCancelled, isTrue);
      expect(find.byType(UpdateSheet), findsNothing);
    },
  );
}
