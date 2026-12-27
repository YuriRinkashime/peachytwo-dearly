import 'package:dearly/core/notifications/notification_models.dart';
import 'package:dearly/core/notifications/notification_providers.dart';
import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/storage/dearly_media_service.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/pastel_card.dart';
import 'package:dearly/features/chat/domain/chat_models.dart';
import 'package:dearly/features/chat/presentation/chat_providers.dart';
import 'package:dearly/features/chat/presentation/chat_screen.dart';
import 'package:dearly/features/chat/presentation/widgets/chat_wallpaper_layer.dart';
import 'package:dearly/features/doodle/domain/doodle_models.dart';
import 'package:dearly/features/doodle/presentation/doodle_providers.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/home_tab_screen.dart';
import 'package:dearly/features/home/presentation/dashboard_providers.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/pet/presentation/couple_pet_screen.dart';
import 'package:dearly/features/pet/presentation/pet_providers.dart';
import 'package:dearly/features/pet/presentation/widgets/couple_pet_illustration.dart';
import 'package:dearly/features/pet/presentation/widgets/pet_minigame_sheet.dart';
import 'package:dearly/features/play/domain/play_models.dart';
import 'package:dearly/features/play/presentation/widgets/most_likely_view.dart';
import 'package:dearly/features/settings/domain/unlink_models.dart';
import 'package:dearly/features/settings/presentation/feedback_providers.dart';
import 'package:dearly/features/settings/presentation/settings_screen.dart';
import 'package:dearly/features/settings/presentation/unlink_providers.dart';
import 'package:dearly/features/settings/presentation/widgets/pin_lock_overlay.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubSessionController extends CoupleSessionController {
  _StubSessionController(this._session);
  final CoupleSessionState _session;

  @override
  Future<CoupleSessionState> build() async => _session;
}

class _StubPendingUnlinkController extends PendingUnlinkController {
  @override
  Future<UnlinkRequest?> build() async => null;
}

class _StubNotificationsController extends CoupleNotificationsController {
  @override
  Future<List<CoupleNotification>> build() async => const [];
}

class _StubChatController extends CoupleMessagesController {
  @override
  Future<List<CoupleMessage>> build() async => const [];
}

class _StubStatusesController extends CoupleStatusesController {
  @override
  Future<List<PartnerStatus>> build() async => const [];
}

class _StubCountdownsController extends CoupleCountdownsController {
  @override
  Future<List<CoupleCountdown>> build() async => const [];
}

class _StubLoveNotesController extends LoveNotesController {
  @override
  Future<List<LoveNote>> build() async => const [];
}

class _StubSharedListController extends SharedListController {
  @override
  Future<List<SharedListItem>> build() async => [
    SharedListItem(
      id: 'item-1',
      coupleId: 'c1',
      title: 'Matcha powder',
      category: SharedListCategory.groceries,
      createdAt: DateTime.utc(2026, 12, 26),
    ),
  ];
}

class _StubDoodlesController extends CoupleDoodlesController {
  @override
  Future<List<CoupleDoodle>> build() async => [
    CoupleDoodle(
      id: 'doodle-1',
      coupleId: 'c1',
      authorId: 'u-partner',
      imagePath: 'doodles/c1/d1.png',
      caption: 'Tiny peach heart',
      pinnedToHome: true,
      createdAt: DateTime.utc(2026, 12, 26),
    ),
  ];
}

class _StubPetDiaryController extends PetDiaryController {
  @override
  Future<List<PetDiaryEntry>> build() async => const [];
}

class _InteractivePetController extends CouplePetController {
  _InteractivePetController(this._initial);
  final CouplePet _initial;

  final List<PetDailyWish> claimedWishes = [];
  final List<int> submittedScores = [];
  final List<(String, String)> decorPurchases = [];

  @override
  Future<CouplePet?> build() async => _initial;

  @override
  Future<PetDailyWishResult> claimDailyWish(PetDailyWish wish) async {
    claimedWishes.add(wish);
    final current = state.asData!.value!;
    final now = DateTime.now().toUtc();
    final updated = CouplePet(
      coupleId: current.coupleId,
      species: current.species,
      name: current.name,
      xp: current.xp + 5,
      stage: CouplePetMath.stageForXp(current.xp + 5),
      treats: current.treats + 1,
      hunger: current.hunger,
      happiness: current.happiness,
      energy: current.energy,
      accessory: current.accessory,
      ownedAccessories: current.ownedAccessories,
      unlockedBadges: {
        ...current.unlockedBadges,
        PetMilestoneBadge.firstFriend.dbValue,
      }.toList(),
      dailyWishDate: DateTime.utc(now.year, now.month, now.day),
      completedWishes: {...current.completedWishes, wish.dbValue}.toList(),
      lastCuddledAt: current.lastCuddledAt,
      lastFedAt: current.lastFedAt,
      updatedAt: now,
    );
    state = AsyncData(updated);
    return PetDailyWishResult(
      ok: true,
      wish: wish,
      treatsAwarded: 1,
      xpGained: 5,
      pet: updated,
    );
  }

  @override
  Future<PetMinigameResult> completeMinigame(int score) async {
    submittedScores.add(score);
    final current = state.asData!.value!;
    final now = DateTime.now().toUtc();
    final treats = CouplePetMath.previewMinigameTreats(score);
    final xpGain = CouplePetMath.previewMinigameXp(score);
    final updated = CouplePet(
      coupleId: current.coupleId,
      species: current.species,
      name: current.name,
      xp: current.xp + xpGain,
      stage: CouplePetMath.stageForXp(current.xp + xpGain),
      treats: current.treats + treats,
      hunger: current.hunger,
      happiness: current.happiness,
      energy: current.energy,
      minigameLastPlayedAt: now,
      minigameHighScore: score > current.minigameHighScore
          ? score
          : current.minigameHighScore,
      unlockedBadges: {
        ...current.unlockedBadges,
        PetMilestoneBadge.firstFriend.dbValue,
        if (score >= 20) PetMilestoneBadge.gamer20.dbValue,
      }.toList(),
      updatedAt: now,
    );
    state = AsyncData(updated);
    return PetMinigameResult(
      ok: true,
      score: score,
      isNewHighScore: score > current.minigameHighScore,
      treatsAwarded: treats,
      xpGained: xpGain,
      newlyUnlockedBadges: [
        if (score >= 20) PetMilestoneBadge.gamer20,
      ],
      pet: updated,
    );
  }

  @override
  Future<PetDecorResult> purchaseOrEquipDecor({
    required String kind,
    required String itemId,
  }) async {
    decorPurchases.add((kind, itemId));
    final current = state.asData!.value!;
    final updated = CouplePet(
      coupleId: current.coupleId,
      species: current.species,
      name: current.name,
      xp: current.xp,
      stage: current.stage,
      treats: current.treats - 5,
      hunger: current.hunger,
      happiness: current.happiness,
      energy: current.energy,
      accessory: kind == 'accessory'
          ? PetAccessory.tryFromDbValue(itemId)
          : current.accessory,
      ownedAccessories: kind == 'accessory'
          ? {...current.ownedAccessories, itemId}.toList()
          : current.ownedAccessories,
      updatedAt: current.updatedAt,
    );
    state = AsyncData(updated);
    return PetDecorResult(
      ok: true,
      purchased: true,
      equipped: true,
      price: 5,
      pet: updated,
    );
  }
}

CoupleSessionState _pairedSession({bool celebrateMonthsary = true}) {
  return CoupleSessionState(
    profile: const UserProfile(
      id: 'u-me',
      nickname: 'Yuri',
      avatarUrl: 'preset:peach',
      coupleId: 'c1',
      onboardingCompleted: true,
    ),
    partnerProfile: const UserProfile(
      id: 'u-partner',
      nickname: 'Yue',
      avatarUrl: 'preset:strawberry',
      coupleId: 'c1',
      onboardingCompleted: true,
    ),
    couple: CoupleSpace(
      id: 'c1',
      partnerAId: 'u-me',
      partnerBId: 'u-partner',
      coupleType: CoupleType.dating,
      anniversaryDate: DateTime(2025, 1, 14),
      celebrateMonthsary: celebrateMonthsary,
      pairedAt: DateTime.utc(2026, 1, 1),
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('1. Most Likely Unanswered vs Answered Partitioning & UI', () {
    test(
      'partitionLikelyRounds splits open vs revealed and prioritizes unvoted rounds when myUserId is set',
      () {
        final now = DateTime.utc(2026, 12, 26, 12, 0);
        final waitingRound = LikelyRound(
          id: 'r-waiting',
          coupleId: 'c1',
          promptText: 'Who’s more likely to forget their umbrella?',
          createdAt: now,
          votes: [
            LikelyVote(
              id: 'v-wait',
              roundId: 'r-waiting',
              coupleId: 'c1',
              voterId: 'u-me',
              pickedUserId: 'u-me',
              votedAt: now,
            ),
          ],
        );
        final needsMyVoteRound = LikelyRound(
          id: 'r-unvoted',
          coupleId: 'c1',
          promptText: 'Who’s more likely to plan a surprise picnic?',
          createdAt: now.subtract(const Duration(minutes: 10)),
        );
        final answeredRound = LikelyRound(
          id: 'r-answered',
          coupleId: 'c1',
          promptText: 'Who’s more likely to fall asleep during a movie?',
          bothVotedAt: now.subtract(const Duration(hours: 1)),
          createdAt: now.subtract(const Duration(hours: 2)),
          votes: [
            LikelyVote(
              id: 'v1',
              roundId: 'r-answered',
              coupleId: 'c1',
              voterId: 'u-me',
              pickedUserId: 'u-partner',
              votedAt: now,
            ),
            LikelyVote(
              id: 'v2',
              roundId: 'r-answered',
              coupleId: 'c1',
              voterId: 'u-partner',
              pickedUserId: 'u-partner',
              votedAt: now,
            ),
          ],
        );

        final split = partitionLikelyRounds(
          [waitingRound, needsMyVoteRound, answeredRound],
          myUserId: 'u-me',
        );

        expect(split.unanswered.map((r) => r.id).toList(), [
          'r-unvoted',
          'r-waiting',
        ]);
        expect(split.answered.map((r) => r.id).toList(), ['r-answered']);
      },
    );

    testWidgets(
      'MostLikelyView shows count pills and agreement summary under Answered tab',
      (tester) async {
        final now = DateTime.utc(2026, 12, 26, 12, 0);
        final openRound = LikelyRound(
          id: 'r-open',
          coupleId: 'c1',
          promptText: 'Who’s more likely to adopt 3 cats?',
          createdAt: now,
        );
        final agreedRound = LikelyRound(
          id: 'r-agreed',
          coupleId: 'c1',
          promptText: 'Who’s more likely to order dessert first?',
          bothVotedAt: now,
          createdAt: now.subtract(const Duration(hours: 1)),
          votes: [
            LikelyVote(
              id: 'v1',
              roundId: 'r-agreed',
              coupleId: 'c1',
              voterId: 'u-me',
              pickedUserId: 'u-me',
              votedAt: now,
            ),
            LikelyVote(
              id: 'v2',
              roundId: 'r-agreed',
              coupleId: 'c1',
              voterId: 'u-partner',
              pickedUserId: 'u-me',
              votedAt: now,
            ),
          ],
        );
        final splitRound = LikelyRound(
          id: 'r-twist',
          coupleId: 'c1',
          promptText: 'Who’s more likely to stay up till 3am?',
          bothVotedAt: now,
          createdAt: now.subtract(const Duration(hours: 2)),
          votes: [
            LikelyVote(
              id: 'v3',
              roundId: 'r-twist',
              coupleId: 'c1',
              voterId: 'u-me',
              pickedUserId: 'u-me',
              votedAt: now,
            ),
            LikelyVote(
              id: 'v4',
              roundId: 'r-twist',
              coupleId: 'c1',
              voterId: 'u-partner',
              pickedUserId: 'u-partner',
              votedAt: now,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: CustomScrollView(
                    slivers: [
                      MostLikelyView(
                        rounds: [openRound, agreedRound, splitRound],
                        myUserId: 'u-me',
                        partnerUserId: 'u-partner',
                        myName: 'Yuri',
                        partnerName: 'Yue',
                        myAvatarEmoji: '🍑',
                        partnerAvatarEmoji: '🍓',
                        onCreatePresetRound: () async {},
                        onCreateCustomRound: (_) async {},
                        onSubmitVote: (_, {pickedUserId, isNobody = false}) async {},
                        onDeleteRound: (_) async {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Unanswered (1)'), findsOneWidget);
        expect(find.text('Answered (2)'), findsOneWidget);
        expect(find.text('Who’s more likely to adopt 3 cats?'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('likely-answered-summary')),
          findsNothing,
        );

        await tester.tap(find.text('Answered (2)'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('likely-answered-summary')),
          findsOneWidget,
        );
        expect(find.text('50% in sync'), findsOneWidget);
        expect(find.text('Twins: 1'), findsOneWidget);
        expect(find.text('Plot twists: 1'), findsOneWidget);
      },
    );
  });

  group('2. Pet 3.0: Mini-Game Scoring/Cooldown, Daily Wishes, Badges & Outfits', () {
    test('CatchPeachRules and CouplePetMath compute scoring, rewards, cooldown, and daily wishes', () {
      var score = 0;
      score = CatchPeachRules.applyCatch(score, CatchPeachItemKind.peach);
      expect(score, 1);
      score = CatchPeachRules.applyCatch(score, CatchPeachItemKind.heart);
      expect(score, 2);
      score = CatchPeachRules.applyCatch(score, CatchPeachItemKind.goldenPeach);
      expect(score, 5);
      expect(CatchPeachRules.applyCatch(99, CatchPeachItemKind.goldenPeach), 100);

      expect(CouplePetMath.previewMinigameTreats(14), 1);
      expect(CouplePetMath.previewMinigameTreats(15), 2);
      expect(CouplePetMath.previewMinigameXp(0), 6);
      expect(CouplePetMath.previewMinigameXp(15), 11);
      expect(CouplePetMath.previewMinigameXp(90), 20);

      final now = DateTime.utc(2026, 12, 26, 12, 0);
      final petCooling = CouplePet(
        coupleId: 'c1',
        species: PetSpecies.peachCat,
        name: 'Mochi',
        xp: 50,
        stage: PetStage.baby,
        treats: 4,
        hunger: 80,
        happiness: 80,
        energy: 80,
        minigameLastPlayedAt: now.subtract(const Duration(minutes: 10)),
        dailyWishDate: DateTime.utc(2026, 12, 26),
        completedWishes: const ['pet_cuddle'],
        lastCuddledAt: now.subtract(const Duration(minutes: 5)),
        updatedAt: now,
      );

      expect(
        CouplePetMath.remainingMinigameCooldownSeconds(petCooling, now: now),
        20 * 60,
      );
      expect(
        CouplePetMath.remainingMinigameCooldownSeconds(
          petCooling,
          now: now.add(const Duration(minutes: 25)),
        ),
        0,
      );
      expect(
        CouplePetMath.isWishClaimedToday(
          petCooling,
          PetDailyWish.petCuddle,
          now: now,
        ),
        isTrue,
      );
      expect(
        CouplePetMath.isWishClaimedToday(
          petCooling,
          PetDailyWish.dailyConnect,
          now: now,
        ),
        isFalse,
      );
      expect(CouplePetMath.dailyWishesClaimedCount(petCooling, now: now), 1);
      expect(CouplePetMath.isPetCuddleWishComplete(petCooling, now: now), isTrue);
      // Next UTC day resets daily wishes cleanly
      expect(
        CouplePetMath.dailyWishesClaimedCount(
          petCooling,
          now: now.add(const Duration(days: 1)),
        ),
        0,
      );
    });

    testWidgets('PetMinigameSheet respects 30-min cooldown countdown', (
      tester,
    ) async {
      final now = DateTime.utc(2026, 12, 26, 12, 0);
      final pet = CouplePet(
        coupleId: 'c1',
        species: PetSpecies.peachCat,
        name: 'Mochi',
        xp: 50,
        stage: PetStage.baby,
        treats: 5,
        hunger: 80,
        happiness: 80,
        energy: 80,
        minigameLastPlayedAt: now.subtract(const Duration(minutes: 5)),
        minigameHighScore: 18,
        updatedAt: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.strawberryMilk.toThemeData(
            graphicsQuality: GraphicsQuality.lite,
          ),
          home: Scaffold(
            body: PetMinigameSheet(
              pet: pet,
              nowProvider: () => now,
              onSubmitScore: (_) async => const PetMinigameResult(ok: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Catch the Peach 🍑'), findsOneWidget);
      expect(find.text('Best: 18'), findsOneWidget);
      expect(find.text('Ready in 25m'), findsOneWidget);
      final startBtn = tester.widget<FilledButton>(
        find.byKey(const ValueKey('pet-minigame-start-btn')),
      );
      expect(startBtn.onPressed, isNull);
    });

    testWidgets(
      'CouplePetScreen renders Daily Wishes, Milestone Badges, Outfits shop tab, and all 4 new outfits',
      (tester) async {
        final now = DateTime.now().toUtc();
        final pet = CouplePet(
          coupleId: 'c1',
          species: PetSpecies.mochiBunny,
          name: 'Mochi',
          xp: 130,
          stage: PetStage.companion,
          treats: 12,
          hunger: 85,
          happiness: 85,
          energy: 85,
          careStreak: 7,
          minigameHighScore: 22,
          unlockedBadges: const ['first_friend', 'streak_7', 'gamer_20'],
          ownedAccessories: const ['cozy_hoodie'],
          accessory: PetAccessory.cozyHoodie,
          lastCuddledAt: now,
          updatedAt: now,
        );
        final petCtrl = _InteractivePetController(pet);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _StubSessionController(_pairedSession()),
              ),
              couplePetProvider.overrideWith(() => petCtrl),
              petDiaryProvider.overrideWith(() => _StubPetDiaryController()),
              coupleStatusesProvider.overrideWith(
                () => _StubStatusesController(),
              ),
              loveNotesProvider.overrideWith(() => _StubLoveNotesController()),
              coupleMessagesProvider.overrideWith(() => _StubChatController()),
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

        // Catch the Peach launcher is visible
        expect(find.text('Play Catch the Peach 🍑'), findsOneWidget);

        // Scroll to Daily Pet Wishes and claim the first wish
        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Daily Pet Wishes'),
          240,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Give your pet a cuddle or feed'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Connect with your partner today'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('pet-wish-claim-pet_cuddle')),
        );
        await tester.pumpAndSettle();
        expect(petCtrl.claimedWishes, [PetDailyWish.petCuddle]);
        expect(find.text('Claimed ✓'), findsOneWidget);

        // Scroll to Milestone Badges
        await tester.scrollUntilVisible(
          find.text('Milestone Badges'),
          260,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        expect(find.text('First Friend'), findsOneWidget);
        expect(find.text('7-Day Streak'), findsOneWidget);
        expect(find.text('Explorer'), findsOneWidget);
        expect(find.text('Peach Catcher'), findsOneWidget);

        // Open Pet Shop -> Outfits tab and verify all 4 new outfits exist
        await tester.tap(find.byTooltip('Cozy Room Shop'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pet-shop-outfits-tab')));
        await tester.pumpAndSettle();

        final shopSheet = find.byType(BottomSheet);
        expect(
          find.descendant(of: shopSheet, matching: find.text('Flower Crown')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: shopSheet, matching: find.text('Cozy Hoodie')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: shopSheet, matching: find.text('Tiny Glasses')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: shopSheet, matching: find.text('Strawberry Hat')),
          findsOneWidget,
        );

        // Purchase Flower Crown
        await tester.tap(
          find.descendant(of: shopSheet, matching: find.text('Flower Crown')),
        );
        await tester.pumpAndSettle();
        expect(petCtrl.decorPurchases, [('accessory', 'flower_crown')]);
      },
    );

    testWidgets('CouplePetIllustration paints all 4 new Pet 3.0 outfits cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.skyBlueberry.toThemeData(
            graphicsQuality: GraphicsQuality.lite,
          ),
          home: Scaffold(
            body: Wrap(
              children: [
                for (final acc in const [
                  PetAccessory.flowerCrown,
                  PetAccessory.cozyHoodie,
                  PetAccessory.tinyGlasses,
                  PetAccessory.strawberryHat,
                ])
                  CouplePetIllustration(
                    species: PetSpecies.peachCat,
                    stage: PetStage.companion,
                    accessory: acc,
                    animate: false,
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CouplePetIllustration), findsNWidgets(4));
    });
  });

  group('3. Six Curated Pastel Themes & Cached Theme Lookup (incl. PIN screen)', () {
    test('All 6 themes map via DearlyThemeId.fromId and persist in SharedPreferences', () async {
      expect(DearlyThemeId.values.length, 6);
      expect(
        DearlyThemeId.fromId('sky_blueberry'),
        DearlyThemeId.skyBlueberry,
      );
      expect(
        DearlyThemeId.fromId('butter_honey'),
        DearlyThemeId.butterHoney,
      );

      for (final theme in DearlyThemeId.values) {
        expect(DearlyThemeId.fromId(theme.id), theme);
        final data = theme.toThemeData();
        expect(data.extension<DearlyPalette>(), isNotNull);
      }

      SharedPreferences.setMockInitialValues({
        DevicePreferenceKeys.cachedThemeId: 'sky_blueberry',
      });
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(
        container.read(themeControllerProvider),
        DearlyThemeId.skyBlueberry,
      );

      container
          .read(themeControllerProvider.notifier)
          .setTheme(DearlyThemeId.butterHoney);
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(themeControllerProvider),
        DearlyThemeId.butterHoney,
      );
      expect(
        prefs.getString(DevicePreferenceKeys.cachedThemeId),
        'butter_honey',
      );
    });

    testWidgets('PinLockGate renders with cached Butter Honey theme immediately', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        DevicePreferenceKeys.cachedThemeId: 'butter_honey',
        DevicePreferenceKeys.privacyPinHash: PinHasher.hashPin('2468'),
      });
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: Consumer(
            builder: (context, ref, _) {
              final activeTheme = ref.watch(themeControllerProvider);
              return MaterialApp(
                theme: activeTheme.toThemeData(
                  graphicsQuality: GraphicsQuality.lite,
                ),
                home: const PinLockGate(child: SizedBox.shrink()),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unlock Peachytwo Dearly'), findsOneWidget);
      final palette = tester
          .element(find.text('Unlock Peachytwo Dearly'))
          .dearlyPalette;
      expect(palette.primary, DearlyPalette.butterHoney.primary);
    });
  });

  group('4. Chat Wallpaper Persistence & Chat Header Picker', () {
    test('DevicePreferences persists all 5 ChatWallpaperStyle values', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(chatWallpaperProvider), ChatWallpaperStyle.clean);

      for (final style in ChatWallpaperStyle.values) {
        await container
            .read(devicePreferencesProvider.notifier)
            .setChatWallpaper(style);
        expect(container.read(chatWallpaperProvider), style);
        expect(
          prefs.getString(DevicePreferenceKeys.chatWallpaper),
          style.storageValue,
        );
      }

      // Reload from SharedPreferences into a fresh ProviderContainer
      final reloaded = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(reloaded.dispose);
      expect(reloaded.read(chatWallpaperProvider), ChatWallpaperStyle.warmDots);
    });

    testWidgets(
      'CoupleChatScreen opens wallpaper sheet from header icon and paints ChatWallpaperLayer in RepaintBoundary',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              coupleSessionProvider.overrideWith(
                () => _StubSessionController(_pairedSession()),
              ),
              coupleNotificationsProvider.overrideWith(
                () => _StubNotificationsController(),
              ),
              coupleMessagesProvider.overrideWith(() => _StubChatController()),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.skyBlueberry.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const CoupleChatScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('chat-wallpaper-layer-clean')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('chat-wallpaper-button')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('chat-wallpaper-option-soft_hearts')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('chat-wallpaper-layer-soft_hearts')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(ChatWallpaperLayer),
            matching: find.byType(RepaintBoundary),
          ),
          findsOneWidget,
        );
        expect(
          prefs.getString(DevicePreferenceKeys.chatWallpaper),
          'soft_hearts',
        );
      },
    );
  });

  group('5. Card Corner Style (PastelCard) & Home Layout Visibility Toggles', () {
    testWidgets('PastelCard reads cozy (24px) vs crisp (14px) radius from theme', (
      tester,
    ) async {
      Future<double> radiusFor(CardCornerStyle style) async {
        await tester.pumpWidget(
          MaterialApp(
            themeAnimationDuration: Duration.zero,
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
              cardCornerStyle: style,
            ),
            home: const Scaffold(
              body: PastelCard(child: Text('Hello Card')),
            ),
          ),
        );
        await tester.pump();
        final decorated = tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(PastelCard),
            matching: find.byType(DecoratedBox),
          ),
        );
        final box = decorated.first.decoration as BoxDecoration;
        return (box.borderRadius as BorderRadius).topLeft.x;
      }

      expect(await radiusFor(CardCornerStyle.cozy), 24.0);
      expect(await radiusFor(CardCornerStyle.crisp), 14.0);
    });

    test('DevicePreferences persists Home section visibility toggles and CardCornerStyle', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(devicePreferencesProvider.notifier);
      await ctrl.setCardCornerStyle(CardCornerStyle.crisp);
      await ctrl.setShowHomeQuickList(false);
      await ctrl.setShowHomeLatestDoodle(false);
      await ctrl.setShowHomeCouplePet(false);
      await ctrl.setShowHomeMonthsary(false);

      final fresh = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(fresh.dispose);

      final restored = fresh.read(devicePreferencesProvider);
      expect(restored.cardCornerStyle, CardCornerStyle.crisp);
      expect(restored.showHomeQuickList, isFalse);
      expect(restored.showHomeLatestDoodle, isFalse);
      expect(restored.showHomeCouplePet, isFalse);
      expect(restored.showHomeMonthsary, isFalse);
      expect(restored.visibleOptionalHomeSectionCount, 0);
    });

    testWidgets(
      'HomeTabScreen hides toggled-off optional sections while keeping Us Right Now always visible',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          DevicePreferenceKeys.showHomeQuickList: false,
          DevicePreferenceKeys.showHomeLatestDoodle: false,
          DevicePreferenceKeys.showHomeCouplePet: false,
          DevicePreferenceKeys.showHomeMonthsary: false,
        });
        final prefs = await SharedPreferences.getInstance();
        final now = DateTime.now().toUtc();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              coupleSessionProvider.overrideWith(
                () => _StubSessionController(
                  _pairedSession(celebrateMonthsary: true),
                ),
              ),
              coupleNotificationsProvider.overrideWith(
                () => _StubNotificationsController(),
              ),
              pendingUnlinkProvider.overrideWith(
                () => _StubPendingUnlinkController(),
              ),
              coupleMessagesProvider.overrideWith(() => _StubChatController()),
              coupleStatusesProvider.overrideWith(
                () => _StubStatusesController(),
              ),
              coupleCountdownsProvider.overrideWith(
                () => _StubCountdownsController(),
              ),
              loveNotesProvider.overrideWith(() => _StubLoveNotesController()),
              sharedListProvider.overrideWith(
                () => _StubSharedListController(),
              ),
              coupleDoodlesProvider.overrideWith(
                () => _StubDoodlesController(),
              ),
              couplePetProvider.overrideWith(
                () => _InteractivePetController(
                  CouplePet(
                    coupleId: 'c1',
                    species: PetSpecies.peachCat,
                    name: 'Mochi',
                    xp: 40,
                    stage: PetStage.baby,
                    treats: 4,
                    hunger: 80,
                    happiness: 80,
                    energy: 80,
                    updatedAt: now,
                  ),
                ),
              ),
              signedMediaUrlProvider.overrideWith((ref, path) async => null),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.butterHoney.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 2400),
                  disableAnimations: true,
                ),
                child: Scaffold(body: HomeTabScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Us Right Now must ALWAYS remain visible.
        expect(find.text('Us Right Now'), findsOneWidget);
        // Hidden optional cards must not appear.
        expect(find.text('Matcha powder'), findsNothing);
        expect(find.text('Tiny peach heart'), findsNothing);
        expect(find.text('Mochi'), findsNothing);
        expect(find.textContaining('Monthsary'), findsNothing);
      },
    );

    testWidgets(
      'SettingsScreen exposes Appearance & Personalization controls and Customize Home sheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              coupleSessionProvider.overrideWith(
                () => _StubSessionController(_pairedSession()),
              ),
              pendingUnlinkProvider.overrideWith(
                () => _StubPendingUnlinkController(),
              ),
              isAppDeveloperProvider.overrideWith((ref) async => false),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final listScrollable = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('APPEARANCE & PERSONALIZATION'),
          250,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();

        expect(find.text('Sky Blueberry'), findsOneWidget);
        expect(find.text('Butter Honey'), findsOneWidget);

        // Toggle Card Style to Crisp while visible
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('settings-card-style-crisp')),
          220,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('settings-card-style-crisp')),
        );
        await tester.pumpAndSettle();
        expect(
          prefs.getString(DevicePreferenceKeys.cardCornerStyle),
          'crisp',
        );

        // Open Customize Home sheet & toggle Quick-List off
        await tester.scrollUntilVisible(
          find.text('Customize Home'),
          250,
          scrollable: listScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Customize Home'));
        await tester.pumpAndSettle();
        expect(
          find.text('Us Right Now (Mood & Status) · Always Visible'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey('home-toggle-quick-list')),
        );
        await tester.pumpAndSettle();
        expect(
          prefs.getBool(DevicePreferenceKeys.showHomeQuickList),
          isFalse,
        );
      },
    );
  });
}
