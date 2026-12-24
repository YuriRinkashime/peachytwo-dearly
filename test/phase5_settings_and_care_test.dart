import 'dart:math';

import 'package:dearly/core/config/supabase_provider.dart';
import 'package:dearly/core/notifications/notification_models.dart';
import 'package:dearly/core/notifications/notification_providers.dart';
import 'package:dearly/core/notifications/sweet_nudge_scheduler.dart';
import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/router/app_router.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/ambient_petals.dart';
import 'package:dearly/core/widgets/dearly_duo.dart';
import 'package:dearly/core/widgets/pastel_card.dart';
import 'package:dearly/features/auth/presentation/auth_controller.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/home_tab_screen.dart';
import 'package:dearly/features/home/presentation/dashboard_providers.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/onboarding/presentation/onboarding_wizard_screen.dart';
import 'package:dearly/features/settings/data/unlink_repository.dart';
import 'package:dearly/features/settings/domain/unlink_models.dart';
import 'package:dearly/features/settings/presentation/settings_screen.dart';
import 'package:dearly/features/settings/presentation/unlink_couple_screen.dart';
import 'package:dearly/features/settings/presentation/unlink_providers.dart';
import 'package:dearly/features/settings/presentation/widgets/pin_lock_overlay.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

class _FakeSessionController extends CoupleSessionController {
  _FakeSessionController(this._session);
  final CoupleSessionState _session;

  @override
  Future<CoupleSessionState> build() async => _session;

  void emit(CoupleSessionState session) => state = AsyncData(session);
}

class _FakePendingUnlinkController extends PendingUnlinkController {
  _FakePendingUnlinkController(this._request);
  final UnlinkRequest? _request;

  @override
  Future<UnlinkRequest?> build() async => _request;
}

class _FakeNotificationsController extends CoupleNotificationsController {
  _FakeNotificationsController(this._items);
  final List<CoupleNotification> _items;
  int boopsSent = 0;
  void insert(CoupleNotification item) {
    state = AsyncData([item, ...state.requireValue]);
  }

  @override
  Future<List<CoupleNotification>> build() async => _items;

  @override
  Future<BoopSendResult?> sendBoop({String? message}) async {
    boopsSent++;
    final notif = CoupleNotification(
      id: 'boop-$boopsSent',
      coupleId: 'c1',
      recipientId: 'partner',
      senderId: 'me',
      type: CoupleNotificationType.boop,
      title: 'Mochi booped you! 🍑',
      body: 'Thinking of you',
      createdAt: DateTime.now().toUtc(),
    );
    return BoopSendResult(
      sent: true,
      retryAfterSeconds: BoopCooldownMath.cooldownSeconds,
      notification: notif,
    );
  }
}

class _ClosingRepository implements UnlinkRepository {
  @override
  Future<UnlinkRequest> confirmUnlink(String requestId) async => UnlinkRequest(
    id: requestId,
    coupleId: 'c1',
    requestedBy: 'partner',
    reason: UnlinkReason.needSpace,
    status: UnlinkRequestStatus.confirmed,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CoupleNotification _moment(String id) => CoupleNotification(
  id: id,
  coupleId: 'c1',
  senderId: 'partner',
  recipientId: 'me',
  type: CoupleNotificationType.loveNote,
  title: 'Note $id',
  body: 'Thinking of you',
  createdAt: DateTime.now().toUtc(),
);

class _FakeStatusesController extends CoupleStatusesController {
  @override
  Future<List<PartnerStatus>> build() async => const [];
}

class _FakeCountdownsController extends CoupleCountdownsController {
  @override
  Future<List<CoupleCountdown>> build() async => const [];
}

class _FakeLoveNotesController extends LoveNotesController {
  @override
  Future<List<LoveNote>> build() async => const [];
}

class _FakeSharedListController extends SharedListController {
  @override
  Future<List<SharedListItem>> build() async => const [];
}

CoupleSessionState _sampleSession() => CoupleSessionState(
  profile: const UserProfile(
    id: 'me',
    nickname: 'Mochi',
    avatarUrl: 'preset:strawberry',
    coupleId: 'c1',
    onboardingCompleted: true,
  ),
  partnerProfile: const UserProfile(
    id: 'partner',
    nickname: 'Peachy',
    avatarUrl: 'preset:peach',
    coupleId: 'c1',
    onboardingCompleted: true,
  ),
  couple: CoupleSpace(
    id: 'c1',
    partnerAId: 'me',
    partnerBId: 'partner',
    coupleType: CoupleType.dating,
    anniversaryDate: DateTime(2025, 2, 14),
  ),
);

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('GraphicsQuality & DevicePreferences persistence', () {
    test('defaults to balanced and persists lite/high locally via SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container1.dispose);

      expect(
        container1.read(graphicsQualityProvider),
        GraphicsQuality.balanced,
      );
      expect(container1.read(devicePreferencesProvider).quietStartHour, 22);
      expect(container1.read(devicePreferencesProvider).quietEndHour, 8);
      expect(container1.read(devicePreferencesProvider).hapticsEnabled, isTrue);

      await container1
          .read(devicePreferencesProvider.notifier)
          .setGraphicsQuality(GraphicsQuality.lite);
      expect(container1.read(graphicsQualityProvider), GraphicsQuality.lite);
      expect(prefs.getString(DevicePreferenceKeys.graphicsQuality), 'lite');

      // Re-reading in a fresh ProviderContainer restores the local setting.
      final container2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container2.dispose);
      expect(container2.read(graphicsQualityProvider), GraphicsQuality.lite);

      await container2
          .read(devicePreferencesProvider.notifier)
          .setGraphicsQuality(GraphicsQuality.high);
      expect(prefs.getString(DevicePreferenceKeys.graphicsQuality), 'high');
    });
  });

  group('Quiet Hours & SweetNudgeScheduler math', () {
    test('curated message bank contains 24 non-empty warm messages', () {
      expect(kSweetNudgeMessages.length, 24);
      for (final msg in kSweetNudgeMessages) {
        expect(msg.title.trim(), isNotEmpty);
        expect(msg.body.trim(), isNotEmpty);
      }
    });

    test(
      'isHourInQuietWindow handles overnight wrap, daytime, and equal hours',
      () {
        // Overnight 22..8
        for (final h in [22, 23, 0, 1, 2, 3, 4, 5, 6, 7]) {
          expect(
            SweetNudgeScheduler.isHourInQuietWindow(
              h,
              quietStartHour: 22,
              quietEndHour: 8,
            ),
            isTrue,
            reason: 'Hour $h should be quiet in 22..8',
          );
        }
        for (final h in [8, 9, 12, 18, 21]) {
          expect(
            SweetNudgeScheduler.isHourInQuietWindow(
              h,
              quietStartHour: 22,
              quietEndHour: 8,
            ),
            isFalse,
            reason: 'Hour $h should be active in 22..8',
          );
        }

        // Same-day window 13..15
        expect(
          SweetNudgeScheduler.isHourInQuietWindow(
            13,
            quietStartHour: 13,
            quietEndHour: 15,
          ),
          isTrue,
        );
        expect(
          SweetNudgeScheduler.isHourInQuietWindow(
            15,
            quietStartHour: 13,
            quietEndHour: 15,
          ),
          isFalse,
        );

        // Equal hours disables quiet window
        expect(
          SweetNudgeScheduler.isHourInQuietWindow(
            10,
            quietStartHour: 10,
            quietEndHour: 10,
          ),
          isFalse,
        );
      },
    );

    test('planUpcomingNudges respects Off, Cozy, Lively and never schedules in quiet hours', () {
      final now = DateTime(2026, 6, 10, 7, 0);

      expect(
        SweetNudgeScheduler.planUpcomingNudges(
          now: now,
          frequency: NudgeFrequency.off,
          quietStartHour: 22,
          quietEndHour: 8,
          random: Random(42),
        ),
        isEmpty,
      );

      final cozy = SweetNudgeScheduler.planUpcomingNudges(
        now: now,
        frequency: NudgeFrequency.cozy,
        quietStartHour: 22,
        quietEndHour: 8,
        daysAhead: 7,
        random: Random(42),
      );
      expect(cozy.length, 7);
      for (final nudge in cozy) {
        expect(nudge.scheduledAt.isAfter(now), isTrue);
        expect(
          SweetNudgeScheduler.isHourInQuietWindow(
            nudge.scheduledAt.hour,
            quietStartHour: 22,
            quietEndHour: 8,
          ),
          isFalse,
        );
      }

      final lively = SweetNudgeScheduler.planUpcomingNudges(
        now: now,
        frequency: NudgeFrequency.lively,
        quietStartHour: 22,
        quietEndHour: 8,
        daysAhead: 5,
        random: Random(7),
      );
      expect(lively.length, inInclusiveRange(10, 15));
      for (final nudge in lively) {
        expect(nudge.scheduledAt.isAfter(now), isTrue);
        expect(
          SweetNudgeScheduler.isHourInQuietWindow(
            nudge.scheduledAt.hour,
            quietStartHour: 22,
            quietEndHour: 8,
          ),
          isFalse,
        );
      }
    });
  });

  group('Privacy PIN hashing, verification & lock controller', () {
    test('PinHasher validates 4 digits, hashes with SHA-256, and verifies accurately', () {
      expect(PinHasher.isValidPin('0429'), isTrue);
      expect(PinHasher.isValidPin('123'), isFalse);
      expect(PinHasher.isValidPin('12345'), isFalse);
      expect(PinHasher.isValidPin('12ab'), isFalse);

      final hash = PinHasher.hashPin('0429');
      expect(hash.length, 64);
      expect(hash, isNot(contains('0429')));
      expect(PinHasher.verifyPin('0429', hash), isTrue);
      expect(PinHasher.verifyPin('0428', hash), isFalse);
      expect(PinHasher.verifyPin('0429', null), isFalse);
    });

    test(
      'PinLockController persists hashed PIN and enforces lock/unlock',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);

        expect(container.read(pinLockControllerProvider).hasPin, isFalse);
        expect(container.read(pinLockControllerProvider).isLocked, isFalse);

        await container
            .read(pinLockControllerProvider.notifier)
            .enablePin('2580');
        expect(container.read(pinLockControllerProvider).hasPin, isTrue);
        expect(container.read(pinLockControllerProvider).isLocked, isFalse);
        expect(
          prefs.getString(DevicePreferenceKeys.privacyPinHash),
          PinHasher.hashPin('2580'),
        );

        container.read(pinLockControllerProvider.notifier).lockIfEnabled();
        expect(container.read(pinLockControllerProvider).isLocked, isTrue);

        expect(
          container.read(pinLockControllerProvider.notifier).unlock('0000'),
          isFalse,
        );
        expect(container.read(pinLockControllerProvider).isLocked, isTrue);
        expect(container.read(pinLockControllerProvider).failedAttempts, 1);

        expect(
          container.read(pinLockControllerProvider.notifier).unlock('2580'),
          isTrue,
        );
        expect(container.read(pinLockControllerProvider).isLocked, isFalse);

        await container.read(pinLockControllerProvider.notifier).removePin();
        expect(container.read(pinLockControllerProvider).hasPin, isFalse);
        expect(prefs.getString(DevicePreferenceKeys.privacyPinHash), isNull);
      },
    );
  });

  group('UnlinkRequest state & 7-day safety net', () {
    test('partner can confirm immediately; requester must wait 7 days', () {
      final createdAt = DateTime.utc(2026, 6, 1, 12, 0);
      final req = UnlinkRequest.fromJson({
        'id': 'req-1',
        'couple_id': 'c1',
        'requested_by': 'me',
        'reason_code': 'need_space',
        'closing_message': '  Wishing you well  ',
        'status': 'pending',
        'created_at': createdAt.toIso8601String(),
        'updated_at': createdAt.toIso8601String(),
      });

      expect(req.reason, UnlinkReason.needSpace);
      expect(req.closingMessage, 'Wishing you well');
      expect(req.isPending, isTrue);

      final oneHourLater = createdAt.add(const Duration(hours: 1));
      expect(req.canConfirmBy('partner', now: oneHourLater), isTrue);
      expect(req.canConfirmBy('me', now: oneHourLater), isFalse);
      expect(req.isSoloSafetyUnlocked(now: oneHourLater), isFalse);
      expect(req.daysRemainingForSolo(now: oneHourLater), 7);

      final sixDaysLater = createdAt.add(const Duration(days: 6, hours: 12));
      expect(req.canConfirmBy('me', now: sixDaysLater), isFalse);
      expect(req.daysRemainingForSolo(now: sixDaysLater), 1);

      final sevenDaysLater = createdAt.add(const Duration(days: 7));
      expect(req.canConfirmBy('me', now: sevenDaysLater), isTrue);
      expect(req.isSoloSafetyUnlocked(now: sevenDaysLater), isTrue);
      expect(req.daysRemainingForSolo(now: sevenDaysLater), 0);

      final cancelled = UnlinkRequest(
        id: 'req-2',
        coupleId: 'c1',
        requestedBy: 'me',
        reason: UnlinkReason.separateWays,
        status: UnlinkRequestStatus.cancelled,
        createdAt: createdAt,
        updatedAt: createdAt,
      );
      expect(cancelled.canConfirmBy('partner', now: sevenDaysLater), isFalse);
      expect(cancelled.canConfirmBy('me', now: sevenDaysLater), isFalse);
    });
  });

  testWidgets(
    'Tier changes remove blur, shadows and ambient work as requested',
    (tester) async {
      Future<void> render(
        GraphicsQuality quality, {
        bool reduced = false,
        bool visible = true,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: quality,
            ),
            themeAnimationDuration: Duration.zero,
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: TickerMode(
                enabled: visible,
                child: const DearlyBackground(
                  ambient: true,
                  child: Center(child: PastelCard(child: Text('Hello'))),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
      }

      int shadows() => tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(PastelCard),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((w) => w.decoration)
          .whereType<BoxDecoration>()
          .expand((d) => d.boxShadow ?? <BoxShadow>[])
          .length;

      await render(GraphicsQuality.high);
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.byType(AmbientPetals), findsOneWidget);
      expect(shadows(), 2);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await render(GraphicsQuality.high, visible: false);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await render(GraphicsQuality.high, reduced: true);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(AmbientPetals), findsNothing);
      await render(GraphicsQuality.balanced);
      expect(shadows(), 1);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(AmbientPetals), findsNothing);
      await render(GraphicsQuality.lite);
      expect(shadows(), 0);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(AmbientPetals), findsNothing);
    },
  );

  testWidgets(
    'Only fresh partner events show, and the lock hides them even after a wrong PIN',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final events = _FakeNotificationsController([_moment('old')]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_sampleSession()),
            ),
            coupleNotificationsProvider.overrideWith(() => events),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            builder: (_, child) => PinLockGate(child: child!),
            home: const Scaffold(body: Text('Dashboard')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Note old'), findsNothing);
      await events.markAsRead('old');
      await tester.pump();
      expect(find.text('Note old'), findsNothing);
      events.insert(_moment('new'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Note new'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Note new'), findsNothing);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(PinLockGate)),
      );
      final lock = container.read(pinLockControllerProvider.notifier);
      await lock.enablePin('1234');
      lock.lockIfEnabled();
      await tester.pumpAndSettle();
      events.insert(_moment('private'));
      await tester.pump();
      expect(find.text('Note private'), findsNothing);
      Future<void> enter(String digits) async {
        for (final digit in digits.split('')) {
          await tester.tap(find.text(digit));
          await tester.pump();
        }
      }

      await enter('0000');
      expect(find.text('That PIN didn’t match. Try again.'), findsOneWidget);
      expect(container.read(pinLockControllerProvider).isLocked, isTrue);
      await tester.pumpAndSettle();
      await enter('1234');
      await tester.pumpAndSettle();
      expect(container.read(pinLockControllerProvider).isLocked, isFalse);
      expect(find.text('Note private'), findsNothing);
    },
  );

  testWidgets(
    'Sign-out skips the farewell and a remote unlink in Lite is immediately readable',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final paired = _sampleSession();
      final session = _FakeSessionController(paired);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coupleSessionProvider.overrideWith(() => session),
            coupleNotificationsProvider.overrideWith(
              () => _FakeNotificationsController([]),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            builder: (_, child) => PinLockGate(child: child!),
            home: const Scaffold(body: Text('Pairing')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      session.emit(const CoupleSessionState());
      await tester.pumpAndSettle();
      expect(find.text('Continue Gently'), findsNothing);
      session.emit(paired);
      await tester.pump();
      session.emit(
        CoupleSessionState(
          profile: paired.profile!.copyWith(clearCoupleId: true),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<DearlyDuo>(find.byType(DearlyDuo)).farewellProgress,
        1,
      );
      expect(find.text('Continue Gently'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.text('Continue Gently'));
      await tester.pumpAndSettle();
      expect(find.text('Continue Gently'), findsNothing);
    },
  );

  testWidgets(
    'Confirmed unlink survives the router redirect and retains the signed-in profile',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final request = UnlinkRequest(
        id: 'u1',
        coupleId: 'c1',
        requestedBy: 'partner',
        reason: UnlinkReason.needSpace,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      const user = User(
        id: 'me',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
      );
      final container = ProviderContainer(
        overrides: [
          supabaseConfiguredProvider.overrideWithValue(true),
          supabaseClientProvider.overrideWithValue(null),
          currentUserProvider.overrideWithValue(user),
          coupleSessionProvider.overrideWith(
            () => _FakeSessionController(_sampleSession()),
          ),
          coupleNotificationsProvider.overrideWith(
            () => _FakeNotificationsController([]),
          ),
          pendingUnlinkProvider.overrideWith(
            () => _FakePendingUnlinkController(request),
          ),
          unlinkRepositoryProvider.overrideWithValue(_ClosingRepository()),
        ],
      );
      addTearDown(container.dispose);
      await container.read(coupleSessionProvider.future);
      final router = container.read(appRouterProvider);
      addTearDown(router.dispose);
      router.go('/settings/unlink');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            theme: DearlyThemeId.midnightLavender.toThemeData(),
            builder: (_, child) => PinLockGate(child: child!),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final confirm = find.text('Confirm & Close Gently');
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Continue Gently'), findsNothing);
      await tester.tap(confirm.last);
      await tester.pumpAndSettle();
      expect(
        find.text('Every chapter matters. Take gentle care of yourself.'),
        findsOneWidget,
      );
      expect(
        tester.widget<DearlyDuo>(find.byType(DearlyDuo).last).farewellProgress,
        1,
      );
      await tester.tap(find.text('Continue Gently'));
      await tester.pumpAndSettle();
      expect(find.text('Continue Gently'), findsNothing);
      expect(router.routerDelegate.currentConfiguration.uri.path, '/pair');
      expect(find.text('Pair up'), findsOneWidget);
      expect(
        container.read(coupleSessionProvider).requireValue.profile?.id,
        'me',
      );
      expect(
        container.read(coupleSessionProvider).requireValue.partnerProfile,
        isNull,
      );
    },
  );

  group('Setup Wizard Graphics Quality step & Phase 5 UI', () {
    testWidgets(
      'Setup Wizard includes Graphics Quality step right after Theme Picker',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: Consumer(
              builder: (context, ref, _) => MaterialApp(
                theme: ref
                    .watch(themeControllerProvider)
                    .toThemeData(
                      graphicsQuality: ref.watch(graphicsQualityProvider),
                    ),
                home: const MediaQuery(
                  data: MediaQueryData(
                    disableAnimations: true,
                    size: Size(360, 780),
                  ),
                  child: OnboardingWizardScreen(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Step 0: Profile
        await tester.enterText(
          find.byKey(const ValueKey('onboarding-nickname')),
          'Peachy',
        );
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Step 1: Theme
        expect(find.text('Pick your vibe'), findsOneWidget);
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Step 2: Graphics Quality
        expect(find.text('Visuals & smoothness'), findsOneWidget);
        expect(find.text('Lite (Smooth & Battery Friendly)'), findsOneWidget);
        expect(find.text('Balanced (Recommended)'), findsOneWidget);
        expect(find.text('High / Ultra'), findsOneWidget);

        await tester.ensureVisible(find.text('High / Ultra'));
        await tester.tap(find.text('High / Ultra'));
        await tester.pumpAndSettle();
        expect(prefs.getString(DevicePreferenceKeys.graphicsQuality), 'high');

        // Step 3: Nudges & Privacy
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Nudges & Privacy'), findsOneWidget);

        // Step 4: Story
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(find.text('Your story together'), findsOneWidget);
        expect(find.text('Save & Pair Up'), findsOneWidget);
      },
    );

    testWidgets(
      'HomeTabScreen shows Boop pill, unread bell badge, and pending unlink banner',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final fakeNotifs = _FakeNotificationsController([
          CoupleNotification(
            id: 'n1',
            coupleId: 'c1',
            recipientId: 'me',
            senderId: 'partner',
            type: CoupleNotificationType.boop,
            title: 'Peachy booped you! 🍑',
            body: 'Thinking of you!',
            isRead: false,
            createdAt: DateTime.now().toUtc(),
          ),
        ]);
        final pendingUnlink = UnlinkRequest(
          id: 'u1',
          coupleId: 'c1',
          requestedBy: 'partner',
          reason: UnlinkReason.needSpace,
          closingMessage: 'Let us take a breather.',
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_sampleSession()),
              ),
              coupleStatusesProvider.overrideWith(_FakeStatusesController.new),
              coupleCountdownsProvider.overrideWith(
                _FakeCountdownsController.new,
              ),
              loveNotesProvider.overrideWith(_FakeLoveNotesController.new),
              sharedListProvider.overrideWith(_FakeSharedListController.new),
              coupleNotificationsProvider.overrideWith(() => fakeNotifs),
              pendingUnlinkProvider.overrideWith(
                () => _FakePendingUnlinkController(pendingUnlink),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const MediaQuery(
                data: MediaQueryData(
                  disableAnimations: true,
                  size: Size(360, 780),
                ),
                child: Scaffold(body: HomeTabScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Boop Peachy'), findsOneWidget);
        expect(find.text('Peachy asked to gently check in'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);

        await tester.tap(find.text('Boop Peachy'));
        await tester.pumpAndSettle();
        expect(fakeNotifs.boopsSent, 1);
        expect(find.text('Booped Peachy! 🍑💕'), findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.text('Booped Peachy! 🍑💕'), findsNothing);

        fakeNotifs.insert(_moment('two'));
        await tester.pump();
        await tester.tap(find.byTooltip('Notifications'));
        await tester.pumpAndSettle();
        expect(find.text('2 unread'), findsOneWidget);
        await tester.drag(find.text('Note two'), const Offset(-230, 0));
        await tester.pumpAndSettle();
        expect(find.text('1 unread'), findsOneWidget);
        expect(find.text('Note two'), findsOneWidget);
        await tester.tap(find.text('Peachy booped you! 🍑'));
        await tester.pumpAndSettle();
        expect(find.text('All caught up 💕'), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsScreen & UnlinkCoupleScreen render grouped controls and partner actions',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_sampleSession()),
              ),
              pendingUnlinkProvider.overrideWith(
                () => _FakePendingUnlinkController(null),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('PROFILE & ACCOUNT'), findsOneWidget);
        expect(find.text('Private'), findsOneWidget);
        await tester.tap(find.byTooltip('Edit profile'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Your Profile'), findsOneWidget);
        Navigator.of(tester.element(find.text('Edit Your Profile'))).pop();
        await tester.pumpAndSettle();

        final scroll = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Lite'),
          200,
          scrollable: scroll,
        );
        await tester.ensureVisible(find.text('Lite'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lite'));
        await tester.pumpAndSettle();
        expect(prefs.getString(DevicePreferenceKeys.graphicsQuality), 'lite');

        await tester.scrollUntilVisible(
          find.text('Send Test Nudge'),
          200,
          scrollable: scroll,
        );
        expect(find.text('Send Test Nudge'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Close This Chapter (Unlink Partner)'),
          200,
          scrollable: scroll,
        );
        expect(
          find.text('Close This Chapter (Unlink Partner)'),
          findsOneWidget,
        );
      },
    );

    testWidgets('UnlinkCoupleScreen renders partner response actions cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final partnerPending = UnlinkRequest(
        id: 'u-partner',
        coupleId: 'c1',
        requestedBy: 'partner',
        reason: UnlinkReason.separateWays,
        closingMessage: 'Thank you for the sweet memories.',
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_sampleSession()),
            ),
            pendingUnlinkProvider.overrideWith(
              () => _FakePendingUnlinkController(partnerPending),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            home: const UnlinkCoupleScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Peachy asked to close this chapter'), findsOneWidget);
      expect(find.text('“Thank you for the sweet memories.”'), findsOneWidget);
      expect(find.text('Pause & Talk First'), findsOneWidget);
      expect(find.text('Confirm & Close Gently'), findsOneWidget);
    });
  });
}
