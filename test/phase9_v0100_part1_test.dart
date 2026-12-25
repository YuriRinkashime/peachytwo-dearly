import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dearly/core/notifications/notification_models.dart';
import 'package:dearly/core/notifications/sweet_nudge_scheduler.dart';
import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/storage/dearly_cached_image.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/swipe_section.dart';
import 'package:dearly/features/decide/domain/decide_models.dart';
import 'package:dearly/features/decide/presentation/widgets/quick_spin_modal.dart';
import 'package:dearly/features/decide/presentation/widgets/tiebreaker_wheel_modal.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/presentation/widgets/mood_status_section.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/pet/presentation/couple_pet_screen.dart';
import 'package:dearly/features/pet/presentation/pet_providers.dart';
import 'package:dearly/features/play/domain/play_models.dart';

class _StubCouplePetController extends CouplePetController {
  _StubCouplePetController(this._pet);
  final CouplePet? _pet;

  @override
  Future<CouplePet?> build() async => _pet;
}

class _StubPetDiaryController extends PetDiaryController {
  _StubPetDiaryController(this._entries);
  final List<PetDiaryEntry> _entries;

  @override
  Future<List<PetDiaryEntry>> build() async => _entries;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // ---------------------------------------------------------------------------
  // 1. DearlyCachedImage stable cacheKey & memCacheWidth
  // ---------------------------------------------------------------------------
  group('DearlyCachedImage stable cacheKey', () {
    test('prefers storagePath over rotating signed URL tokens', () {
      const storagePath = 'memories/couple-1/mem_12345.jpg';
      final keyA = DearlyCachedImage.resolveCacheKey(
        imageUrl: 'https://example.supabase.co/storage/v1/object/sign/dearly-media/$storagePath?token=AAA',
        storagePath: storagePath,
      );
      final keyB = DearlyCachedImage.resolveCacheKey(
        imageUrl: 'https://example.supabase.co/storage/v1/object/sign/dearly-media/$storagePath?token=BBB',
        storagePath: storagePath,
      );

      expect(keyA, equals(storagePath));
      expect(keyB, equals(storagePath));
      expect(keyA, equals(keyB));
    });

    test('falls back to imageUrl when storagePath is null or blank', () {
      const url = 'https://example.com/photo.jpg';
      expect(
        DearlyCachedImage.resolveCacheKey(imageUrl: url, storagePath: null),
        equals(url),
      );
      expect(
        DearlyCachedImage.resolveCacheKey(imageUrl: url, storagePath: '   '),
        equals(url),
      );
    });

    testWidgets('passes storagePath as cacheKey and memCacheWidth to CachedNetworkImage', (
      tester,
    ) async {
      const path = 'memories/c1/mem_99.jpg';
      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.strawberryMilk.toThemeData(
            graphicsQuality: GraphicsQuality.lite,
          ),
          home: const Scaffold(
            body: DearlyCachedImage(
              imageUrl: 'https://example.com/signed?token=xyz',
              storagePath: path,
              memCacheWidth: DearlyCachedImage.thumbnailMemCacheWidth,
            ),
          ),
        ),
      );

      final cached = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(cached.cacheKey, equals(path));
      expect(cached.memCacheWidth, equals(640));
    });
  });

  // ---------------------------------------------------------------------------
  // 2. Status Countdown expiry, formatting & "Right Now" UI + mood deep-link
  // ---------------------------------------------------------------------------
  group('Status Countdown & Right Now', () {
    test('StatusCountdownMath formats remaining times and detects expiry', () {
      final now = DateTime.utc(2026, 12, 26, 12, 0, 0);

      expect(
        StatusCountdownMath.formatRemaining(
          now.add(const Duration(hours: 1, minutes: 14)),
          now: now,
        ),
        equals('1h 14m left'),
      );
      expect(
        StatusCountdownMath.formatRemaining(
          now.add(const Duration(hours: 2)),
          now: now,
        ),
        equals('2h left'),
      );
      expect(
        StatusCountdownMath.formatRemaining(
          now.add(const Duration(minutes: 25)),
          now: now,
        ),
        equals('25m left'),
      );
      expect(
        StatusCountdownMath.formatRemaining(
          now.add(const Duration(seconds: 40)),
          now: now,
        ),
        equals('< 1m left'),
      );
      expect(
        StatusCountdownMath.formatRemaining(now, now: now),
        isNull,
      );
      expect(
        StatusCountdownMath.formatRemaining(
          now.subtract(const Duration(minutes: 5)),
          now: now,
        ),
        isNull,
      );
      expect(StatusCountdownMath.isExpired(now, now: now), isTrue);
      expect(
        StatusCountdownMath.isExpired(
          now.add(const Duration(minutes: 1)),
          now: now,
        ),
        isFalse,
      );
      expect(StatusCountdownMath.isExpired(null, now: now), isFalse);
    });

    test('StatusDurationPreset resolves timers accurately', () {
      final now = DateTime.utc(2026, 12, 26, 10, 0);
      expect(StatusDurationPreset.none.resolveExpiresAt(now: now), isNull);
      expect(
        StatusDurationPreset.m30.resolveExpiresAt(now: now),
        equals(now.add(const Duration(minutes: 30))),
      );
      expect(
        StatusDurationPreset.h1.resolveExpiresAt(now: now),
        equals(now.add(const Duration(hours: 1))),
      );
      expect(
        StatusDurationPreset.h2.resolveExpiresAt(now: now),
        equals(now.add(const Duration(hours: 2))),
      );
      expect(
        StatusDurationPreset.h4.resolveExpiresAt(now: now),
        equals(now.add(const Duration(hours: 4))),
      );
      final tomorrow = StatusDurationPreset.untilTomorrow.resolveExpiresAt(
        now: now,
      );
      expect(tomorrow, isNotNull);
      expect(tomorrow!.isAfter(now), isTrue);
    });

    test('mood and pet_care notifications resolve deep-link routes properly', () {
      final moodNotif = CoupleNotification(
        id: 'n1',
        coupleId: 'c1',
        recipientId: 'u2',
        senderId: 'u1',
        type: CoupleNotificationType.mood,
        title: 'Yuri updated their mood 🥺',
        body: 'Missing you 🥺',
        payload: const {'route': '/home', 'open_partner_note': true},
        createdAt: DateTime.utc(2026, 12, 26),
      );
      final moodTarget = NotificationDeepLink.fromNotification(moodNotif);
      expect(moodTarget, isNotNull);
      expect(moodTarget!.route, equals('/home'));
      expect(moodTarget.openPartnerNote, isTrue);
      expect(moodTarget.toLocation(), equals('/home?openPartnerNote=1'));

      final serialized = NotificationDeepLink.serializePayload(moodNotif);
      final parsed = NotificationDeepLink.parsePayload(serialized);
      expect(parsed?.route, equals('/home'));
      expect(parsed?.openPartnerNote, isTrue);

      final petNotif = CoupleNotification(
        id: 'n2',
        coupleId: 'c1',
        recipientId: 'u2',
        senderId: 'u1',
        type: CoupleNotificationType.petCare,
        title: 'Yuri cared for Mochi 🐾',
        body: 'Yuri fed Mochi a sweet Peach Treat 🍑',
        payload: const {'route': '/pet'},
        createdAt: DateTime.utc(2026, 12, 26),
      );
      final petTarget = NotificationDeepLink.fromNotification(petNotif);
      expect(petTarget?.route, equals('/pet'));
      expect(petTarget?.toLocation(), equals('/pet'));
    });

    testWidgets('MoodStatusSection displays countdown pill, Right Now chip, and hides expired status', (
      tester,
    ) async {
      final now = DateTime.now().toUtc();
      final activeStatus = PartnerStatus(
        userId: 'u1',
        coupleId: 'c1',
        moodEmoji: '✨',
        moodLabel: 'Happy & cozy',
        statusNote: 'Study sprint',
        statusExpiresAt: now.add(const Duration(hours: 1, minutes: 15)),
        nowPlayingType: NowPlayingType.music,
        nowPlayingTitle: 'Laufey — From The Start',
        nowPlayingUrl: 'https://open.spotify.com/track/123',
        updatedAt: now,
      );
      final expiredStatus = PartnerStatus(
        userId: 'u2',
        coupleId: 'c1',
        moodEmoji: '😴',
        moodLabel: 'Sleepy',
        statusNote: 'Old expired note',
        statusExpiresAt: now.subtract(const Duration(minutes: 10)),
        updatedAt: now.subtract(const Duration(hours: 2)),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: MoodStatusSection(
                  myName: 'Alex',
                  partnerName: 'Yuri',
                  myAvatar: AvatarPreset.presets.first,
                  partnerAvatar: AvatarPreset.presets[2],
                  myStatus: activeStatus,
                  partnerStatus: expiredStatus,
                  onSaveStatusDraft: (_) async {},
                ),
              ),
            ),
          ),
        ),
      );

      // Active status shows countdown pill & Right Now vibe title.
      expect(find.textContaining('1h 1'), findsOneWidget);
      expect(find.text('Laufey — From The Start'), findsOneWidget);

      // Expired partner status auto-clears to "Quiet right now".
      expect(find.text('Quiet right now'), findsOneWidget);
      expect(find.text('“Old expired note”'), findsNothing);
    });
  });

  // ---------------------------------------------------------------------------
  // 3. Pet 2.0 Adventure, Decor Catalog & Living Pet Care Notifications
  // ---------------------------------------------------------------------------
  group('Pet 2.0 & Living Pet Care Notifications', () {
    test('Room Shop decor catalog prices stay within 4..8 Peach Treats', () {
      for (final bg in PetRoomBackdrop.values) {
        if (bg == PetRoomBackdrop.sunnyWindow) {
          expect(bg.priceTreats, equals(0));
        } else {
          expect(bg.priceTreats, inInclusiveRange(4, 8));
        }
      }
      for (final prop in PetRoomProp.values) {
        expect(prop.priceTreats, inInclusiveRange(4, 8));
      }
    });

    test('CouplePet.fromJson parses Pet 2.0 fields and adventure readiness', () {
      final now = DateTime.utc(2026, 12, 26, 15, 0);
      final pet = CouplePet.fromJson({
        'couple_id': 'c1',
        'species': 'peach_cat',
        'name': 'Mochi',
        'xp': 45,
        'stage': 'baby',
        'treats': 10,
        'hunger': 75,
        'happiness': 80,
        'energy': 70,
        'room_backdrop': 'sakura_cafe',
        'owned_backdrops': ['sunny_window', 'sakura_cafe'],
        'room_props': ['fairy_lights'],
        'owned_props': ['fairy_lights'],
        'care_streak': 5,
        'adventure_destination': 'boba_alley',
        'adventure_started_at': now.subtract(const Duration(hours: 2)).toIso8601String(),
        'adventure_ends_at': now.subtract(const Duration(minutes: 1)).toIso8601String(),
        'collected_stickers': ['sticker_boba_cup'],
        'updated_at': now.toIso8601String(),
      });

      expect(pet.roomBackdrop, equals(PetRoomBackdrop.sakuraCafe));
      expect(pet.ownsBackdrop(PetRoomBackdrop.sakuraCafe), isTrue);
      expect(pet.ownsProp(PetRoomProp.fairyLights), isTrue);
      expect(pet.hasPropPlaced(PetRoomProp.fairyLights), isTrue);
      expect(pet.careStreak, equals(5));
      expect(pet.isOnAdventure, isTrue);
      expect(pet.isAdventureReady(now: now), isTrue);
      expect(pet.collectedStickers, contains('sticker_boba_cup'));
    });

    test('PetCareNotificationPlanner strictly honors Quiet Hours and preferences', () {
      final nowLocal = DateTime(2026, 12, 26, 21, 30);
      final pet = CouplePet(
        coupleId: 'c1',
        species: PetSpecies.peachCat,
        name: 'Mochi',
        xp: 50,
        stage: PetStage.baby,
        treats: 6,
        hunger: 46, // drops to <=45 within ~30m -> 22:00 (inside quiet hours!)
        happiness: 46, // drops within ~40m -> 22:10 (inside quiet hours!)
        energy: 46, // drops within ~40m -> 22:10 (inside quiet hours!)
        adventureDestination: PetAdventureDestination.starlightHill,
        adventureStartedAt: nowLocal.toUtc(),
        adventureEndsAt: nowLocal.add(const Duration(hours: 2)).toUtc(), // 23:30 (quiet!)
        updatedAt: nowLocal.toUtc(),
      );

      // Disabled via petRemindersEnabled
      final disabledPlans = PetCareNotificationPlanner.plan(
        pet: pet,
        prefs: const DevicePreferences(
          notificationsEnabled: true,
          petRemindersEnabled: false,
          quietStartHour: 22,
          quietEndHour: 8,
        ),
        now: nowLocal,
      );
      expect(disabledPlans, isEmpty);

      // Enabled with Quiet Hours 22:00 - 08:00
      const prefs = DevicePreferences(
        notificationsEnabled: true,
        petRemindersEnabled: true,
        quietStartHour: 22,
        quietEndHour: 8,
      );
      final plans = PetCareNotificationPlanner.plan(
        pet: pet,
        prefs: prefs,
        now: nowLocal,
      );

      expect(plans.length, equals(4));
      for (final plan in plans) {
        expect(
          SweetNudgeScheduler.isHourInQuietWindow(
            plan.scheduledAt.hour,
            quietStartHour: 22,
            quietEndHour: 8,
          ),
          isFalse,
          reason: 'Notification ${plan.kind} at ${plan.scheduledAt} violated Quiet Hours',
        );
        expect(plan.scheduledAt.hour, equals(8));
        expect(plan.scheduledAt.minute, equals(5));
      }
    });

    testWidgets('CouplePetScreen supports tap-to-pet bubble, adventures, diary, and decor shop', (
      tester,
    ) async {
      final now = DateTime.now().toUtc();
      final pet = CouplePet(
        coupleId: 'c1',
        species: PetSpecies.peachCat,
        name: 'Mochi',
        xp: 45,
        stage: PetStage.baby,
        treats: 10,
        hunger: 85,
        happiness: 85,
        energy: 85,
        careStreak: 4,
        roomBackdrop: PetRoomBackdrop.sunnyWindow,
        ownedBackdrops: const ['sunny_window'],
        updatedAt: now,
      );
      final diary = [
        PetDiaryEntry(
          id: 'd1',
          coupleId: 'c1',
          eventType: 'feed',
          summary: 'Yuri fed Mochi a sweet Peach Treat 🍑',
          createdAt: now,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            couplePetProvider.overrideWith(
              () => _StubCouplePetController(pet),
            ),
            petDiaryProvider.overrideWith(
              () => _StubPetDiaryController(diary),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const CouplePetScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap pet stage to trigger speech bubble
      await tester.tap(find.text('Tap Mochi to say hi 💕'));
      await tester.pump();
      expect(find.textContaining('days together'), findsOneWidget);

      // Verify 2-Hour Adventures & Care Diary sections render
      await tester.scrollUntilVisible(
        find.text('2-Hour Adventures'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('2-Hour Adventures'), findsOneWidget);
      expect(find.text('Boba Alley'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Care Diary & Keepsakes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Yuri fed Mochi a sweet Peach Treat 🍑'), findsOneWidget);

      // Open Decor Shop sheet from AppBar icon
      await tester.tap(find.byTooltip('Cozy Room Shop'));
      await tester.pumpAndSettle();
      expect(find.text('Sakura Cafe'), findsOneWidget);
      expect(find.text('Unlock · 4 🍑'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------------
  // 4. Spin the Wheel root-navigator accessibility above floating bottom nav
  // ---------------------------------------------------------------------------
  group('Root navigator modal clearance above 5-button bottom nav', () {
    testWidgets('QuickSpinWheelModal opens on root Navigator above bottom nav bar', (
      tester,
    ) async {
      late BuildContext branchContext;
      String? pickedWinner;

      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.strawberryMilk.toThemeData(
            graphicsQuality: GraphicsQuality.lite,
          ),
          home: Scaffold(
            extendBody: true,
            body: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (ctx) {
                  branchContext = ctx;
                  return Center(
                    child: FilledButton(
                      onPressed: () async {
                        pickedWinner = await QuickSpinWheelModal.show(
                          branchContext,
                          initialOptions: const ['Ramen', 'Sushi'],
                          random: math.Random(1),
                        );
                      },
                      child: const Text('Open Quick Spin'),
                    ),
                  );
                },
              ),
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: SizedBox(
                height: 84,
                child: ColoredBox(
                  color: Colors.pink.shade100,
                  child: const Center(child: Text('FLOATING_BOTTOM_NAV')),
                ),
              ),
            ),
          ),
        ),
      );

      // Verify clearance helper accounts for base 112.0 + bottom padding.
      expect(kBottomNavClearance, equals(112.0));
      expect(
        branchContext.bottomNavClearance,
        greaterThanOrEqualTo(kBottomNavClearance),
      );

      await tester.tap(find.text('Open Quick Spin'));
      await tester.pumpAndSettle();

      // Spin CTA must be hittable above the bottom nav bar (root navigator).
      final spinButton = find.text('Spin (2 options)');
      expect(spinButton, findsOneWidget);
      expect(spinButton.hitTestable(), findsOneWidget);

      await tester.tap(spinButton);
      await tester.pumpAndSettle();

      final confirmButton = find.text('Let’s Go!');
      expect(confirmButton.hitTestable(), findsOneWidget);
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      expect(pickedWinner, anyOf('Ramen', 'Sushi'));
    });

    testWidgets('TiebreakerWheelModal opens on root Navigator above bottom nav bar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      late BuildContext branchContext;
      DecideMatchEntry? picked;

      final matches = [
        DecideMatchEntry(
          match: DecideMatch(
            id: 'm1',
            coupleId: 'c1',
            cardId: 'card1',
            matchedAt: DateTime.utc(2026, 12, 26),
          ),
          card: DecideCard(
            id: 'card1',
            coupleId: 'c1',
            category: DecideCategory.food,
            title: 'Ramen',
            emoji: '🍜',
            createdAt: DateTime.utc(2026, 12, 26),
          ),
        ),
        DecideMatchEntry(
          match: DecideMatch(
            id: 'm2',
            coupleId: 'c1',
            cardId: 'card2',
            matchedAt: DateTime.utc(2026, 12, 26),
          ),
          card: DecideCard(
            id: 'card2',
            coupleId: 'c1',
            category: DecideCategory.food,
            title: 'Sushi',
            emoji: '🍣',
            createdAt: DateTime.utc(2026, 12, 26),
          ),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.strawberryMilk.toThemeData(
            graphicsQuality: GraphicsQuality.lite,
          ),
          home: Scaffold(
            extendBody: true,
            body: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (ctx) {
                  branchContext = ctx;
                  return Center(
                    child: FilledButton(
                      onPressed: () async {
                        picked = await TiebreakerWheelModal.show(
                          branchContext,
                          activeMatches: matches,
                          random: math.Random(2),
                        );
                      },
                      child: const Text('Open Tiebreaker'),
                    ),
                  );
                },
              ),
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: SizedBox(
                height: 84,
                child: ColoredBox(
                  color: Colors.pink.shade100,
                  child: const Center(child: Text('FLOATING_BOTTOM_NAV')),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Tiebreaker'));
      await tester.pumpAndSettle();

      final spinWheelButton = find.text('Spin the Wheel');
      expect(spinWheelButton.hitTestable(), findsOneWidget);
      await tester.tap(spinWheelButton);
      await tester.pumpAndSettle();

      final pickButton = find.text('Pick This One!');
      expect(pickButton.hitTestable(), findsOneWidget);
      await tester.tap(pickButton);
      await tester.pumpAndSettle();

      expect(picked, isNotNull);
    });
  });

  // ---------------------------------------------------------------------------
  // 5. Play Partner-Waiting Dot Logic & Segment Indicator UI
  // ---------------------------------------------------------------------------
  group('Play partner-waiting dot logic', () {
    test('computes waiting dots accurately across all 5 Play game tabs', () {
      const me = 'user-a';
      const partner = 'user-b';
      final now = DateTime.utc(2026, 12, 26, 12, 0);

      final dailyWaiting = DailyPromptEntry(
        id: 'dp1',
        coupleId: 'c1',
        promptDate: DateTime(2026, 12, 26),
        promptId: 1,
        promptText: 'What made you smile?',
        category: DailyPromptCategory.sweet,
        partnerBAnsweredAt: now,
        createdAt: now,
      );

      final totWaiting = TotSession(
        id: 'tot1',
        coupleId: 'c1',
        slotKey: '2026-12-26-H12',
        promptIds: const ['p1'],
        partnerBCompletedAt: now,
        createdAt: now,
      );

      final sentenceWaiting = SentenceRound(
        id: 'sr1',
        coupleId: 'c1',
        slotKey: '2026-12-26-H12',
        promptId: 'sp1',
        promptText: 'Our next date should be...',
        category: SentenceCategory.sweet,
        partnerBAnsweredAt: now,
        createdAt: now,
      );

      final likelyWaiting = [
        LikelyRound(
          id: 'lr1',
          coupleId: 'c1',
          promptText: 'Who steals the blanket?',
          createdAt: now,
          votes: [
            LikelyVote(
              id: 'v1',
              roundId: 'lr1',
              coupleId: 'c1',
              voterId: partner,
              pickedUserId: me,
              votedAt: now,
            ),
          ],
        ),
      ];

      final triviaWaiting = [
        CoupleTrivia(
          id: 't1',
          coupleId: 'c1',
          authorId: partner,
          questionText: 'My favorite snack?',
          options: const ['Boba', 'Mochi', 'Fries'],
          correctIndex: 1,
          createdAt: now,
        ),
      ];

      final allWaiting = PlayWaitingDots.compute(
        myUserId: me,
        partnerAId: me,
        partnerBId: partner,
        dailyPrompt: dailyWaiting,
        totSession: totWaiting,
        sentenceRound: sentenceWaiting,
        likelyRounds: likelyWaiting,
        triviaItems: triviaWaiting,
      );
      expect(allWaiting.tabDots, equals([true, true, true, true, true]));
      expect(allWaiting.anyWaiting, isTrue);

      // Once user submits / games reveal, dots clear cleanly.
      final noneWaiting = PlayWaitingDots.compute(
        myUserId: me,
        partnerAId: me,
        partnerBId: partner,
        dailyPrompt: dailyWaiting.copyWith(
          partnerAAnsweredAt: now,
          bothAnsweredAt: now,
        ),
        totSession: totWaiting.copyWith(
          partnerACompletedAt: now,
          bothCompletedAt: now,
        ),
        sentenceRound: sentenceWaiting.copyWith(
          partnerAAnsweredAt: now,
          bothAnsweredAt: now,
        ),
        likelyRounds: [likelyWaiting.first.copyWith(bothVotedAt: now)],
        triviaItems: [
          triviaWaiting.first.copyWith(
            guessedBy: me,
            guessedIndex: 1,
            isCorrect: true,
            answeredAt: now,
          ),
        ],
      );
      expect(noneWaiting.tabDots, equals([false, false, false, false, false]));
      expect(noneWaiting.anyWaiting, isFalse);
    });

    testWidgets('ScrollingSegments renders dot indicators only for waiting tabs', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.strawberryMilk.toThemeData(
            graphicsQuality: GraphicsQuality.lite,
          ),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ScrollingSegments(
                labels: const [
                  'Daily',
                  'This or That',
                  'Finish It',
                  'Most Likely',
                  'Trivia',
                ],
                dots: const [true, false, true, false, true],
                index: 0,
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('segment-dot-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('segment-dot-1')), findsNothing);
      expect(find.byKey(const ValueKey('segment-dot-2')), findsOneWidget);
      expect(find.byKey(const ValueKey('segment-dot-3')), findsNothing);
      expect(find.byKey(const ValueKey('segment-dot-4')), findsOneWidget);
    });
  });
}
