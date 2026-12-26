import 'dart:math';

import 'package:dearly/core/widgets/dearly_icons.dart';
import 'package:dearly/core/notifications/notification_models.dart';
import 'package:dearly/core/notifications/notification_providers.dart';
import 'package:dearly/core/notifications/sweet_nudge_scheduler.dart';
import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/storage/dearly_media_service.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/ambient_petals.dart';
import 'package:dearly/core/widgets/cozy_motion.dart';
import 'package:dearly/features/decide/decide_screen.dart';
import 'package:dearly/features/decide/domain/decide_models.dart';
import 'package:dearly/features/decide/presentation/decide_providers.dart';
import 'package:dearly/features/decide/presentation/widgets/quick_spin_modal.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/home_tab_screen.dart';
import 'package:dearly/features/home/presentation/dashboard_providers.dart';
import 'package:dearly/features/monthsary/domain/monthsary_models.dart';
import 'package:dearly/features/monthsary/presentation/monthsary_hub_screen.dart';
import 'package:dearly/features/monthsary/presentation/monthsary_providers.dart';
import 'package:dearly/features/monthsary/presentation/widgets/anniversary_monthsary_helper.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/play/domain/play_models.dart';
import 'package:dearly/features/play/presentation/widgets/know_me_trivia_view.dart';
import 'package:dearly/features/play/presentation/widgets/most_likely_view.dart';
import 'package:dearly/features/play/presentation/widgets/play_controls.dart';
import 'package:dearly/features/settings/domain/unlink_models.dart';
import 'package:dearly/features/settings/presentation/unlink_providers.dart';
import 'package:dearly/features/settings/presentation/widgets/pin_lock_overlay.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSessionController extends CoupleSessionController {
  _FakeSessionController(this._session);
  final CoupleSessionState _session;

  @override
  Future<CoupleSessionState> build() async => _session;
}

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

class _FakePendingUnlinkController extends PendingUnlinkController {
  @override
  Future<UnlinkRequest?> build() async => null;
}

class _FakeNotificationsController extends CoupleNotificationsController {
  int sendAttempts = 0;

  @override
  Future<List<CoupleNotification>> build() async => const [];

  @override
  Future<BoopSendResult?> sendBoop({String? message}) async {
    sendAttempts++;
    ref
        .read(boopCooldownProvider.notifier)
        .startCooldownSeconds(BoopCooldownMath.cooldownSeconds);
    return BoopSendResult(
      sent: true,
      retryAfterSeconds: BoopCooldownMath.cooldownSeconds,
      notification: CoupleNotification(
        id: 'b-$sendAttempts',
        coupleId: 'c1',
        recipientId: 'partner',
        senderId: 'me',
        type: CoupleNotificationType.boop,
        title: 'Mochi booped you! 🍑',
        body: 'Thinking of you',
        createdAt: DateTime.now().toUtc(),
      ),
    );
  }
}

class _FakeDecideCardsController extends DecideCardsController {
  _FakeDecideCardsController(this._cards);
  final List<DecideCard> _cards;

  @override
  Future<List<DecideCard>> build() async => _cards;
}

class _FakeDecideSwipesController extends DecideSwipesController {
  @override
  Future<List<DecideSwipe>> build() async => const [];
}

class _FakeDecideMatchesController extends DecideMatchesController {
  @override
  Future<List<DecideMatch>> build() async => const [];
}

class _FakePartnerSwipedIdsController extends DecidePartnerSwipedIdsController {
  _FakePartnerSwipedIdsController(this._ids);
  final Set<String> _ids;

  @override
  Future<Set<String>> build() async => _ids;
}

class _Entries extends MonthsaryEntriesController {
  @override
  Future<List<MonthsaryEntry>> build() async {
    final now = DateTime.now();
    return [
      MonthsaryEntry(
        id: 'entry',
        coupleId: 'us',
        monthNumber: 1,
        targetDate: now,
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}

class _Items extends MonthsaryItemsController {
  @override
  Future<List<MonthsaryItem>> build() async => [
    for (final type in [
      MonthsaryItemType.giftLink,
      MonthsaryItemType.proofPhoto,
    ])
      MonthsaryItem(
        id: type.name,
        entryId: 'entry',
        coupleId: 'us',
        itemType: type,
        title: type.label,
        url: 'https://example.com/gift',
        createdAt: DateTime.now(),
      ),
  ];
}

void _narrow(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  for (final theme in DearlyThemeId.values) {
    testWidgets('Monthsary tickets and photos at 360dp in ${theme.id}', (
      tester,
    ) async {
      _narrow(tester);
      final session = CoupleSessionState(
        profile: const UserProfile(id: 'me', coupleId: 'us'),
        couple: CoupleSpace(
          id: 'us',
          partnerAId: 'me',
          partnerBId: 'you',
          coupleType: CoupleType.dating,
          anniversaryDate: DateTime.now(),
          celebrateMonthsary: true,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(session),
            ),
            monthsaryEntriesProvider.overrideWith(_Entries.new),
            monthsaryItemsProvider.overrideWith(_Items.new),
          ],
          child: MaterialApp(
            theme: theme.toThemeData(graphicsQuality: GraphicsQuality.high),
            home: const MonthsaryHubScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.byType(AmbientPetals), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is DearlyIcon && w.glyph == DearlyGlyph.link,
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.open_in_new_rounded), findsOneWidget);
      await tester.drag(find.text('Gifts & Surprises'), const Offset(-170, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.byTooltip('Delete photo'), findsOneWidget);
      expect(find.text('Proof Photo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Trivia at 360dp separates a long badge, delete and correct answer icons',
    (tester) async {
      _narrow(tester);
      const option = 'Strawberry shortcake with extra cream and fresh berries';
      final items = [
        CoupleTrivia(
          id: '1',
          coupleId: 'us',
          authorId: 'me',
          questionText: 'My favorite?',
          options: const [option, 'Cake', 'Pie'],
          correctIndex: 0,
          createdAt: DateTime.now(),
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.matchaCream.toThemeData(),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(20),
                  sliver: KnowMeTriviaView(
                    items: items,
                    score: TriviaScoreSummary.compute(items, myUserId: 'me'),
                    myUserId: 'me',
                    myName: 'Mochi',
                    partnerName: 'A really long partner nickname',
                    onCreateQuestion: ({
                      required questionText,
                      required options,
                      required correctIndex,
                    }) async {},
                    onSubmitGuess: (_, _) async {},
                    onDeleteQuestion: (_) async {},
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(PlayPill)).right,
        lessThan(tester.getRect(find.byTooltip('Delete trivia')).left),
      );
      expect(
        tester.getRect(find.text(option)).right,
        lessThan(tester.getRect(find.byIcon(Icons.check_circle_rounded)).left),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Lite spins immediately with the keyboard up and clears stale picks on edit',
    (tester) async {
      _narrow(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.warmPeach.toThemeData(
            graphicsQuality: GraphicsQuality.lite,
          ),
          home: const Scaffold(
            resizeToAvoidBottomInset: false,
            body: QuickSpinWheelModal(),
          ),
        ),
      );
      final fields = find.byType(TextField);
      await tester.enterText(fields.first, 'Picnic');
      await tester.enterText(fields.last, 'Movie');
      await tester.pump();
      final spin = find.text('Spin (2 options)');
      expect(tester.getRect(spin).bottom, lessThan(500));
      await tester.tap(spin);
      await tester.pump();
      expect(find.text('QUICK SPIN WINNER ✨'), findsOneWidget);
      expect(find.text('Spinning…'), findsNothing);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit choices'));
      await tester.pumpAndSettle();
      expect(find.text('Picnic'), findsOneWidget);
      expect(find.text('Movie'), findsOneWidget);
      expect(find.text('Let’s Go!'), findsNothing);
      await tester.enterText(fields.last, 'picnic');
      await tester.pump();
      expect(find.text('Enter at least 2 options'), findsOneWidget);
    },
  );

  testWidgets(
    'Quick Spin adds six choices, removes a middle choice and reveals the result',
    (tester) async {
      _narrow(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.midnightLavender.toThemeData(
            graphicsQuality: GraphicsQuality.high,
          ),
          home: Scaffold(body: QuickSpinWheelModal(random: Random(2))),
        ),
      );
      final fields = find.byType(TextField);
      for (var i = 0; i < 6; i++) {
        if (i >= 2) {
          final add = find.textContaining('Add option');
          await tester.ensureVisible(add);
          await tester.tap(add);
          await tester.pumpAndSettle();
        }
        await tester.enterText(fields.at(i), 'Choice $i');
        await tester.pump();
      }
      expect(find.textContaining('Add option'), findsNothing);
      expect(find.text('Spin (6 options)'), findsOneWidget);
      final remove = find.byTooltip('Remove option').at(2);
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.text('Choice 2'), findsNothing);
      expect(find.text('Choice 3'), findsOneWidget);
      await tester.tap(find.text('Spin (5 options)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Spinning…'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('QUICK SPIN WINNER ✨'), findsOneWidget);
      expect(find.text('Choice 2'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  group('Cached Theme before PIN unlock & Notification defaults', () {
    test('fresh installs default notificationsEnabled to true and hasAskedNotificationPermission to false', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final dp = container.read(devicePreferencesProvider);
      expect(dp.notificationsEnabled, isTrue);
      expect(dp.hasAskedNotificationPermission, isFalse);
      expect(dp.cachedThemeId, 'strawberry_milk');
    });

    testWidgets(
      'PinLockGate renders immediately in cached Matcha Cream theme before unlock',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          DevicePreferenceKeys.cachedThemeId: DearlyThemeId.matchaCream.id,
          DevicePreferenceKeys.privacyPinHash: PinHasher.hashPin('2468'),
        });
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              coupleNotificationsProvider.overrideWith(
                _FakeNotificationsController.new,
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) {
                final theme = ref.watch(themeControllerProvider);
                return MaterialApp(
                  theme: theme.toThemeData(),
                  builder: (_, child) => PinLockGate(child: child!),
                  home: const Scaffold(body: Text('Secret Home')),
                );
              },
            ),
          ),
        );
        expect(find.text('Unlock Peachytwo Dearly'), findsOneWidget);
        final lockElement = tester.element(
          find.text('Unlock Peachytwo Dearly'),
        );
        expect(
          lockElement.dearlyPalette.background,
          DearlyPalette.matchaCream.background,
        );
        expect(
          lockElement.dearlyPalette.primary,
          DearlyPalette.matchaCream.primary,
        );
        await tester.tap(find.text('1'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        final press = find.ancestor(
          of: find.text('1'),
          matching: find.byType(CozyPressScale),
        );
        final scale = find.descendant(
          of: press,
          matching: find.byType(ScaleTransition),
        );
        expect(
          tester.widget<ScaleTransition>(scale.first).scale.value,
          lessThan(1),
        );
        expect(
          tester.widget<AnimatedScale>(find.byType(AnimatedScale).first).scale,
          greaterThan(1),
        );
      },
    );
  });

  group('Boop 5-minute cooldown math & Home pill UI', () {
    test('BoopCooldownMath computes remaining seconds and friendly labels', () {
      final now = DateTime.utc(2026, 12, 24, 10, 0, 0);
      expect(BoopCooldownMath.remainingSeconds(null, now: now), 0);
      expect(
        BoopCooldownMath.remainingSeconds(
          now.subtract(const Duration(seconds: 5)),
          now: now,
        ),
        0,
      );
      expect(
        BoopCooldownMath.remainingSeconds(
          now.add(const Duration(minutes: 4, seconds: 20)),
          now: now,
        ),
        260,
      );

      expect(BoopCooldownMath.formatRemaining(300), '5m left');
      expect(BoopCooldownMath.formatRemaining(240), '4m left');
      expect(BoopCooldownMath.formatRemaining(61), '2m left');
      expect(BoopCooldownMath.formatRemaining(60), '1m left');
      expect(BoopCooldownMath.formatRemaining(45), '45s left');
      expect(BoopCooldownMath.formatRemaining(0), '');

      final blocked = BoopSendResult.fromRpc({
        'sent': false,
        'retry_after_seconds': 215,
        'notification': null,
      });
      expect(blocked.sent, isFalse);
      expect(blocked.retryAfterSeconds, 215);
      expect(blocked.notification, isNull);
    });

    testWidgets(
      'HomeTabScreen Boop pill transitions into 5m cooldown and blocks rapid taps',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final fakeNotifs = _FakeNotificationsController();

        final session = CoupleSessionState(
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
            anniversaryDate: DateTime(2025, 6, 15),
            celebrateMonthsary: true,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              coupleStatusesProvider.overrideWith(_FakeStatusesController.new),
              coupleCountdownsProvider.overrideWith(
                _FakeCountdownsController.new,
              ),
              loveNotesProvider.overrideWith(_FakeLoveNotesController.new),
              sharedListProvider.overrideWith(_FakeSharedListController.new),
              coupleNotificationsProvider.overrideWith(() => fakeNotifs),
              pendingUnlinkProvider.overrideWith(
                _FakePendingUnlinkController.new,
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const MediaQuery(
                data: MediaQueryData(
                  disableAnimations: true,
                  size: Size(360, 800),
                ),
                child: Scaffold(body: HomeTabScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Boop pill once -> triggers cooldown and blocks second tap.
        expect(find.text('Boop Peachy'), findsOneWidget);
        await tester.tap(find.text('Boop Peachy'));
        await tester.pumpAndSettle();

        expect(fakeNotifs.sendAttempts, 1);
        expect(find.text('Booped · 5m left'), findsOneWidget);

        await tester.tap(find.text('Booped · 5m left'));
        await tester.pump();
        expect(fakeNotifs.sendAttempts, 1);

        // Scroll down to verify Monthsary Hub card is visible when celebrate_monthsary is ON.
        await tester.scrollUntilVisible(
          find.textContaining('Monthsary Hub'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('Monthsary Hub'), findsOneWidget);
      },
    );
  });

  group('Monthsary next-date, anniversary-days math & reminder planning', () {
    test('handles month-end clamping, leap years, ordinals, and next date', () {
      final jan31 = DateTime(2024, 1, 31);
      // 2024 is a leap year: Month 1 -> Feb 29, Month 2 -> Mar 31, Month 13 -> Feb 28 2025
      expect(MonthsaryMath.dateForMonthNumber(jan31, 1), DateTime(2024, 2, 29));
      expect(MonthsaryMath.dateForMonthNumber(jan31, 2), DateTime(2024, 3, 31));
      expect(
        MonthsaryMath.dateForMonthNumber(jan31, 13),
        DateTime(2025, 2, 28),
      );

      final anniv = DateTime(2026, 3, 15);
      final onMonthsary = MonthsaryMath.nextMonthsary(
        anniv,
        now: DateTime(2026, 6, 15),
      );
      expect(onMonthsary.monthNumber, 3);
      expect(onMonthsary.daysUntil, 0);
      expect(onMonthsary.isToday, isTrue);

      final beforeNext = MonthsaryMath.nextMonthsary(
        anniv,
        now: DateTime(2026, 6, 16),
      );
      expect(beforeNext.monthNumber, 4);
      expect(beforeNext.targetDate, DateTime(2026, 7, 15));
      expect(beforeNext.daysUntil, 29);

      expect(
        MonthsaryMath.daysUntilNextAnniversary(
          anniv,
          now: DateTime(2026, 3, 10),
        ),
        5,
      );
      expect(
        MonthsaryMath.daysUntilNextAnniversary(
          anniv,
          now: DateTime(2026, 3, 15),
        ),
        0,
      );

      expect(MonthsaryMath.ordinal(1), '1st');
      expect(MonthsaryMath.ordinal(2), '2nd');
      expect(MonthsaryMath.ordinal(3), '3rd');
      expect(MonthsaryMath.ordinal(4), '4th');
      expect(MonthsaryMath.ordinal(11), '11th');
      expect(MonthsaryMath.ordinal(12), '12th');
      expect(MonthsaryMath.ordinal(13), '13th');
      expect(MonthsaryMath.ordinal(21), '21st');
    });

    test('planReminders schedules 3d before, 1d before, and morning-of outside Quiet Hours', () {
      final plans = MonthsaryMath.planReminders(
        anniversaryDate: DateTime(2026, 1, 20),
        quietStartHour: 22,
        quietEndHour: 10, // quiet until 10 AM -> should shift to 10:00
        now: DateTime(2026, 2, 10, 12, 0),
      );
      expect(plans.length, 6); // 2 upcoming months x 3 reminders
      final month1 = plans.where((p) => p.monthNumber == 1).toList();
      expect(month1.map((p) => p.daysBefore).toList(), [3, 1, 0]);
      for (final plan in plans) {
        expect(plan.scheduledAt.hour, 10);
        expect(
          SweetNudgeScheduler.isHourInQuietWindow(
            plan.scheduledAt.hour,
            quietStartHour: 22,
            quietEndHour: 10,
          ),
          isFalse,
        );
      }
    });

    testWidgets(
      'AnniversaryMonthsaryHelper shows days until anniversary and toggle',
      (tester) async {
        var celebrate = false;
        final target = DateTime.now().add(const Duration(days: 10));
        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => AnniversaryMonthsaryHelper(
                  anniversaryDate: target,
                  celebrateMonthsary: celebrate,
                  onCelebrateMonthsaryChanged: (v) =>
                      setState(() => celebrate = v),
                ),
              ),
            ),
          ),
        );

        expect(
          find.text('10 days until your next anniversary'),
          findsOneWidget,
        );
        expect(find.text('Celebrate Monthsaries too?'), findsOneWidget);

        await tester.tap(find.byType(Switch));
        await tester.pump();
        expect(celebrate, isTrue);
      },
    );
  });

  group('Most Likely "Nobody" vote & 3-round anti-spam cap', () {
    test('LikelyVote & LikelyRound agree when both pick Nobody and cap open rounds at 3', () {
      final now = DateTime.utc(2026, 12, 24);
      final v1 = LikelyVote.fromJson({
        'id': 'v1',
        'round_id': 'r1',
        'couple_id': 'c1',
        'voter_id': 'me',
        'picked_user_id': null,
        'is_nobody': true,
        'voted_at': now.toIso8601String(),
      });
      final v2 = LikelyVote.fromJson({
        'id': 'v2',
        'round_id': 'r1',
        'couple_id': 'c1',
        'voter_id': 'partner',
        'picked_user_id': null,
        'is_nobody': true,
        'voted_at': now.toIso8601String(),
      });
      final v3 = LikelyVote.fromJson({
        'id': 'v3',
        'round_id': 'r2',
        'couple_id': 'c1',
        'voter_id': 'partner',
        'picked_user_id': 'me',
        'is_nobody': false,
        'voted_at': now.toIso8601String(),
      });

      expect(v1.isNobody, isTrue);
      expect(v1.pickedUserId, isNull);

      final agreedNobody = LikelyRound(
        id: 'r1',
        coupleId: 'c1',
        promptText: 'Who forgets anniversaries?',
        bothVotedAt: now,
        createdAt: now,
        votes: [v1, v2],
      );
      expect(agreedNobody.agreed, isTrue);
      expect(agreedNobody.agreedOnNobody, isTrue);
      expect(agreedNobody.agreedPickedUserId, isNull);

      final splitNobody = LikelyRound(
        id: 'r2',
        coupleId: 'c1',
        promptText: 'Who burns toast?',
        bothVotedAt: now,
        createdAt: now,
        votes: [v1, v3],
      );
      expect(splitNobody.agreed, isFalse);
      expect(splitNobody.agreedOnNobody, isFalse);

      final openRounds = [
        for (var i = 0; i < 3; i++)
          LikelyRound(
            id: 'open-$i',
            coupleId: 'c1',
            promptText: 'Open $i',
            createdAt: now,
          ),
      ];
      expect(countOpenLikelyRounds(openRounds), 3);
      expect(canCreateLikelyRound(openRounds), isFalse);
      expect(canCreateLikelyRound([openRounds[0], agreedNobody]), isTrue);
    });

    testWidgets(
      'MostLikelyView shows Nobody button and blocks creating new round at 3 open rounds',
      (tester) async {
        final now = DateTime.utc(2026, 12, 24);
        bool? votedNobody;
        String? votedRound;

        final threeOpen = [
          for (var i = 0; i < 3; i++)
            LikelyRound(
              id: 'open-$i',
              coupleId: 'c1',
              promptText: 'Open question $i?',
              createdAt: now,
            ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  MostLikelyView(
                    rounds: threeOpen,
                    myUserId: 'me',
                    partnerUserId: 'partner',
                    myName: 'Mochi',
                    partnerName: 'Peachy',
                    myAvatarEmoji: '🍓',
                    partnerAvatarEmoji: '🍑',
                    onCreatePresetRound: () async {},
                    onCreateCustomRound: (_) async {},
                    onSubmitVote:
                        (
                          roundId, {
                          String? pickedUserId,
                          bool isNobody = false,
                        }) async {
                          votedRound = roundId;
                          votedNobody = isNobody;
                        },
                    onDeleteRound: (_) async {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining(
            'Finish your open rounds first before starting a new one!',
          ),
          findsOneWidget,
        );
        expect(find.text('Nobody 🤷'), findsAtLeastNWidgets(1));

        await tester.tap(find.text('Nobody 🤷').first);
        await tester.pumpAndSettle();
        expect(votedRound, 'open-0');
        expect(votedNobody, isTrue);
      },
    );
  });

  group('Decide Quick Spin, dismissible explainer & partner-swiped hint', () {
    test(
      'QuickSpinHelper normalizes, deduplicates, and validates 2..6 options',
      () {
        expect(QuickSpinHelper.canSpin(['Ramen']), isFalse);
        expect(QuickSpinHelper.canSpin(['Ramen', '  ramen  ']), isFalse);
        expect(QuickSpinHelper.canSpin(['Ramen', 'Burger']), isTrue);

        final normalized = QuickSpinHelper.normalizeOptions([
          '  Ramen ',
          '',
          'burger',
          'BURGER',
          'Samgyup',
          'Sushi',
          'Pizza',
          'Tacos',
          'Extra 7th dropped',
        ]);
        expect(normalized, [
          'Ramen',
          'burger',
          'Samgyup',
          'Sushi',
          'Pizza',
          'Tacos',
        ]);
        expect(normalized.length, QuickSpinHelper.maxOptions);
      },
    );

    testWidgets(
      'QuickSpinWheelModal lets users type options and spin immediately',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            home: MediaQuery(
              data: const MediaQueryData(
                disableAnimations: true,
                size: Size(380, 820),
              ),
              child: Scaffold(
                body: QuickSpinWheelModal(
                  initialOptions: const ['Ramen', 'Burger', 'Samgyup'],
                  random: Random(1),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Spin (3 options)'), findsOneWidget);
        await tester.ensureVisible(find.text('Spin (3 options)'));
        await tester.tap(find.text('Spin (3 options)'));
        await tester.pumpAndSettle();

        expect(find.text('QUICK SPIN WINNER ✨'), findsOneWidget);
      },
    );

    testWidgets(
      'DecideScreen shows dismissible explainer and partner-swiped hint chip',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final card = DecideCard(
          id: 'card-1',
          coupleId: 'c1',
          category: DecideCategory.food,
          title: 'Ramen Night',
          emoji: '🍜',
          isPreset: true,
          createdAt: DateTime.utc(2026, 12, 24),
        );
        final session = const CoupleSessionState(
          profile: UserProfile(id: 'me', nickname: 'Mochi', coupleId: 'c1'),
          partnerProfile: UserProfile(
            id: 'partner',
            nickname: 'Peachy',
            coupleId: 'c1',
          ),
          couple: CoupleSpace(
            id: 'c1',
            partnerAId: 'me',
            partnerBId: 'partner',
            coupleType: CoupleType.dating,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              decideCardsProvider.overrideWith(
                () => _FakeDecideCardsController([card]),
              ),
              decideSwipesProvider.overrideWith(
                _FakeDecideSwipesController.new,
              ),
              decideMatchesProvider.overrideWith(
                _FakeDecideMatchesController.new,
              ),
              decidePartnerSwipedIdsProvider.overrideWith(
                () => _FakePartnerSwipedIdsController({'card-1'}),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const MediaQuery(
                data: MediaQueryData(
                  disableAnimations: true,
                  size: Size(360, 820),
                ),
                child: Scaffold(body: DecideScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Quick Spin'), findsOneWidget);
        expect(
          find.text('Swipe privately. Two yeses make a match!'),
          findsOneWidget,
        );
        expect(find.text('Peachy already swiped 👀'), findsOneWidget);

        // Dismiss explainer banner
        await tester.tap(find.byTooltip('Dismiss tip'));
        await tester.pumpAndSettle();
        expect(
          find.text('Swipe privately. Two yeses make a match!'),
          findsNothing,
        );
      },
    );
  });

  group('Profile bio, custom PFP path & birthday visibility parsing', () {
    test('UserProfile & CoupleSpace parse new v0.7.0 fields cleanly', () {
      final profile = UserProfile.fromJson({
        'id': 'u1',
        'nickname': 'Mochi',
        'bio': '  Matcha enthusiast & cozy gamer  ',
        'avatar_url': 'avatars/u1/pfp_1234.jpg',
        'birthday': '2001-05-19',
        'birthday_visibility': 'public',
        'theme_id': 'matcha_cream',
        'onboarding_completed': true,
        'couple_id': 'c1',
      });

      expect(profile.bio, 'Matcha enthusiast & cozy gamer');
      expect(profile.hasBio, isTrue);
      expect(profile.avatarUrl, 'avatars/u1/pfp_1234.jpg');
      expect(DearlyMediaService.isCustomStoragePath(profile.avatarUrl), isTrue);
      expect(DearlyMediaService.isCustomStoragePath('preset:peach'), isFalse);
      expect(profile.birthdayVisibility, BirthdayVisibility.public);

      final defaultVisibility = UserProfile.fromJson({
        'id': 'u2',
        'nickname': 'Peachy',
        'bio': '   ',
      });
      expect(defaultVisibility.bio, isNull);
      expect(defaultVisibility.hasBio, isFalse);
      expect(defaultVisibility.birthdayVisibility, BirthdayVisibility.private);

      final couple = CoupleSpace.fromJson({
        'id': 'c1',
        'partner_a_id': 'u1',
        'partner_b_id': 'u2',
        'couple_type': 'dating',
        'anniversary_date': '2025-02-14',
        'celebrate_monthsary': true,
      });
      expect(couple.celebrateMonthsary, isTrue);
    });
  });
}
