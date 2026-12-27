import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/storage/dearly_media_service.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/cozy_motion.dart';
import 'package:dearly/features/chat/domain/chat_models.dart';
import 'package:dearly/features/chat/presentation/chat_providers.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/presentation/dashboard_providers.dart';
import 'package:dearly/features/memories/community_screen.dart';
import 'package:dearly/features/memories/domain/community_moderation_models.dart';
import 'package:dearly/features/memories/domain/memory_models.dart';
import 'package:dearly/features/memories/presentation/memories_providers.dart';
import 'package:dearly/features/memories/presentation/widgets/memory_post_card.dart';
import 'package:dearly/features/memories/presentation/widgets/report_community_sheet.dart';
import 'package:dearly/features/monthsary/domain/monthsary_models.dart';
import 'package:dearly/features/monthsary/presentation/monthsary_hub_screen.dart';
import 'package:dearly/features/monthsary/presentation/monthsary_providers.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/pet/presentation/couple_pet_screen.dart';
import 'package:dearly/features/pet/presentation/pet_providers.dart';
import 'package:dearly/features/settings/domain/feedback_models.dart';
import 'package:dearly/features/settings/domain/unlink_models.dart';
import 'package:dearly/features/settings/presentation/developer_feedback_screen.dart';
import 'package:dearly/features/settings/presentation/feedback_providers.dart';
import 'package:dearly/features/settings/presentation/settings_screen.dart';
import 'package:dearly/features/settings/presentation/unlink_providers.dart';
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

class _StubPetController extends CouplePetController {
  _StubPetController(this._pet);
  CouplePet _pet;
  final List<PetDailyWish> claimedWishes = [];
  int adventureClaimCount = 0;

  @override
  Future<CouplePet?> build() async => _pet;

  @override
  Future<PetDailyWishResult> claimDailyWish(PetDailyWish wish) async {
    claimedWishes.add(wish);
    final nowUtc = DateTime.now().toUtc();
    final dateStr =
        '${nowUtc.year.toString().padLeft(4, '0')}-${nowUtc.month.toString().padLeft(2, '0')}-${nowUtc.day.toString().padLeft(2, '0')}';
    final updated = CouplePet.fromJson({
      'couple_id': _pet.coupleId,
      'species': _pet.species.dbValue,
      'name': _pet.name,
      'xp': _pet.xp + 5,
      'stage': _pet.stage.dbValue,
      'treats': _pet.treats + 1,
      'hunger': _pet.hunger,
      'happiness': _pet.happiness,
      'energy': _pet.energy,
      'adventure_destination': _pet.adventureDestination?.dbValue,
      'adventure_started_at': _pet.adventureStartedAt?.toIso8601String(),
      'adventure_ends_at': _pet.adventureEndsAt?.toIso8601String(),
      'daily_wish_date': dateStr,
      'completed_wishes': [..._pet.completedWishes, wish.dbValue],
      'updated_at': nowUtc.toIso8601String(),
    });
    _pet = updated;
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
  Future<PetAdventureClaimResult> claimAdventure() async {
    adventureClaimCount++;
    final nowUtc = DateTime.now().toUtc();
    final updated = CouplePet.fromJson({
      'couple_id': _pet.coupleId,
      'species': _pet.species.dbValue,
      'name': _pet.name,
      'xp': _pet.xp + 15,
      'stage': _pet.stage.dbValue,
      'treats': _pet.treats + 2,
      'hunger': _pet.hunger,
      'happiness': _pet.happiness,
      'energy': _pet.energy,
      'adventure_destination': null,
      'adventure_started_at': null,
      'adventure_ends_at': null,
      'collected_stickers': const ['sticker_boba_cup'],
      'updated_at': nowUtc.toIso8601String(),
    });
    _pet = updated;
    state = AsyncData(updated);
    return PetAdventureClaimResult(
      ok: true,
      treatsAwarded: 2,
      xpGained: 15,
      destination: PetAdventureDestination.bobaAlley,
      stickerId: 'sticker_boba_cup',
      isNewSticker: true,
      postcardNote: 'Mochi sipped brown-sugar boba!',
      pet: updated,
    );
  }
}

class _StubPetDiaryController extends PetDiaryController {
  @override
  Future<List<PetDiaryEntry>> build() async => const [];
}

class _StubStatusesController extends CoupleStatusesController {
  @override
  Future<List<PartnerStatus>> build() async => const [];
}

class _StubLoveNotesController extends LoveNotesController {
  @override
  Future<List<LoveNote>> build() async => const [];
}

class _StubChatController extends CoupleMessagesController {
  @override
  Future<List<CoupleMessage>> build() async => const [];
}

class _StubMonthsaryEntriesController extends MonthsaryEntriesController {
  _StubMonthsaryEntriesController(this._entries);
  final List<MonthsaryEntry> _entries;

  @override
  Future<List<MonthsaryEntry>> build() async => _entries;
}

class _StubMonthsaryItemsController extends MonthsaryItemsController {
  _StubMonthsaryItemsController(this._items);
  List<MonthsaryItem> _items;
  final List<String> revealedIds = [];
  List<MonthsaryItem>? refreshedItems;

  @override
  Future<void> refresh() async {
    _items = refreshedItems ?? _items;
    state = AsyncData(_items);
  }

  @override
  Future<List<MonthsaryItem>> build() async => _items;

  @override
  Future<MonthsaryItem> revealEarly(MonthsaryItem item) async {
    revealedIds.add(item.id);
    final updated = item.copyWith(
      revealedEarlyAt: DateTime.now().toUtc(),
      isLockedSurprise: false,
    );
    _items = [for (final i in _items) i.id == item.id ? updated : i];
    state = AsyncData(_items);
    return updated;
  }
}

class _StubMemoriesController extends MemoriesController {
  _StubMemoriesController(this._feed);
  final MemoriesFeedState _feed;
  final List<String> modDeletedPostIds = [];
  final List<(String, CommunityReportReason, String)> reportedPosts = [];

  @override
  Future<MemoriesFeedState> build() async => _feed;

  @override
  Future<void> modDeletePost(MemoryPost post) async {
    modDeletedPostIds.add(post.id);
    final current = state.asData?.value ?? _feed;
    state = AsyncData(
      current.copyWith(
        posts: current.posts.where((p) => p.id != post.id).toList(),
      ),
    );
  }

  @override
  Future<void> reportCommunityPost({
    required MemoryPost post,
    required CommunityReportReason reason,
    String details = '',
  }) async {
    reportedPosts.add((post.id, reason, details));
  }
}

class _StubDeveloperFeedbackController extends DeveloperFeedbackController {
  _StubDeveloperFeedbackController(this._items);
  final List<AppFeedbackItem> _items;

  @override
  Future<List<AppFeedbackItem>> build() async => _items;
}

class _StubDeveloperReportsController
    extends DeveloperCommunityReportsController {
  _StubDeveloperReportsController(this._items);
  final List<CommunityReportItem> _items;
  final List<String> dismissedIds = [];
  final List<String> modDeletedReportIds = [];

  @override
  Future<List<CommunityReportItem>> build() async => _items;

  @override
  Future<void> updateStatus(
    String reportId,
    CommunityReportStatus status,
  ) async {
    if (status == CommunityReportStatus.dismissed) {
      dismissedIds.add(reportId);
    }
    final current = state.asData?.value ?? _items;
    state = AsyncData([
      for (final r in current)
        if (r.id == reportId) r.copyWith(status: status) else r,
    ]);
  }

  @override
  Future<void> modDeleteReportedTarget(CommunityReportItem report) async {
    modDeletedReportIds.add(report.id);
    final current = state.asData?.value ?? _items;
    state = AsyncData([
      for (final r in current)
        if (r.id == report.id)
          r.copyWith(status: CommunityReportStatus.removed, targetExists: false)
        else
          r,
    ]);
  }
}

class _StubPendingUnlinkController extends PendingUnlinkController {
  @override
  Future<UnlinkRequest?> build() async => null;
}

CoupleSessionState _pairedSession({
  String myId = 'user-me',
  String partnerId = 'user-partner',
  String myNickname = 'Yuri',
  String partnerNickname = 'Yue',
  DateTime? anniversaryDate,
}) {
  return CoupleSessionState(
    profile: UserProfile(
      id: myId,
      nickname: myNickname,
      avatarUrl: 'preset:peach',
      onboardingCompleted: true,
      coupleId: 'couple-1',
    ),
    partnerProfile: UserProfile(
      id: partnerId,
      nickname: partnerNickname,
      avatarUrl: 'preset:strawberry',
      onboardingCompleted: true,
      coupleId: 'couple-1',
    ),
    couple: CoupleSpace(
      id: 'couple-1',
      partnerAId: myId,
      partnerBId: partnerId,
      coupleType: CoupleType.dating,
      anniversaryDate: anniversaryDate ?? DateTime(2026, 6, 15),
      celebrateMonthsary: true,
      pairedAt: DateTime.utc(2026, 1, 1),
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Pet UTC+8 Daily Wish persistence & Adventure Claim button flip', () {
    test('CouplePet.fromJson parses Postgres date-only daily_wish_date as UTC calendar date without UTC+8 day-shift bug', () {
      final pet = CouplePet.fromJson({
        'couple_id': 'couple-1',
        'species': 'peach_cat',
        'name': 'Mochi',
        'xp': 50,
        'stage': 'baby',
        'treats': 4,
        'hunger': 80,
        'happiness': 80,
        'energy': 80,
        'daily_wish_date': '2026-12-27',
        'last_streak_date': '2026-12-27',
        'completed_wishes': ['pet_cuddle'],
        'updated_at': '2026-12-27T15:05:00Z',
      });

      expect(pet.dailyWishDate, DateTime.utc(2026, 12, 27));
      expect(pet.lastStreakDate, DateTime.utc(2026, 12, 27));

      // 2026-12-27 23:30 UTC+8 == 2026-12-27 15:30 UTC -> STILL claimed!
      expect(
        CouplePetMath.isWishClaimedToday(
          pet,
          PetDailyWish.petCuddle,
          now: DateTime.utc(2026, 12, 27, 15, 30),
        ),
        isTrue,
      );
      // 2026-12-28 07:55 UTC+8 == 2026-12-27 23:55 UTC -> STILL claimed!
      expect(
        CouplePetMath.isWishClaimedToday(
          pet,
          PetDailyWish.petCuddle,
          now: DateTime.utc(2026, 12, 27, 23, 55),
        ),
        isTrue,
      );
      // 2026-12-28 08:05 UTC+8 == 2026-12-28 00:05 UTC -> resets at UTC midnight
      expect(
        CouplePetMath.isWishClaimedToday(
          pet,
          PetDailyWish.petCuddle,
          now: DateTime.utc(2026, 12, 28, 0, 5),
        ),
        isFalse,
      );
    });

    testWidgets(
      'Claiming Daily Wish and finished Adventure immediately flip UI to Claimed ✓ and clear Claim button',
      (tester) async {
        final nowUtc = DateTime.now().toUtc();
        final pet = CouplePet(
          coupleId: 'couple-1',
          species: PetSpecies.peachCat,
          name: 'Mochi',
          xp: 45,
          stage: PetStage.baby,
          treats: 3,
          hunger: 85,
          happiness: 85,
          energy: 85,
          lastCuddledAt: nowUtc,
          adventureDestination: PetAdventureDestination.bobaAlley,
          adventureStartedAt: nowUtc.subtract(const Duration(hours: 3)),
          adventureEndsAt: nowUtc.subtract(const Duration(minutes: 5)),
          updatedAt: nowUtc,
        );
        final petCtrl = _StubPetController(pet);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _StubSessionController(_pairedSession()),
              ),
              couplePetProvider.overrideWith(() => petCtrl),
              petDiaryProvider.overrideWith(_StubPetDiaryController.new),
              coupleStatusesProvider.overrideWith(_StubStatusesController.new),
              loveNotesProvider.overrideWith(_StubLoveNotesController.new),
              coupleMessagesProvider.overrideWith(_StubChatController.new),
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

        final scrollable = find.byType(Scrollable).first;

        // 1) Claim Daily Wish -> immediately flips to Claimed ✓
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('pet-wish-claim-pet_cuddle')),
          220,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('pet-wish-claim-pet_cuddle')),
        );
        await tester.pumpAndSettle();

        expect(petCtrl.claimedWishes, [PetDailyWish.petCuddle]);
        expect(
          find.byKey(const ValueKey('pet-wish-claim-pet_cuddle')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('pet-wish-claimed-pet_cuddle')),
          findsOneWidget,
        );
        expect(find.text('Claimed ✓'), findsOneWidget);

        // 2) Claim ready Adventure -> postcard opens, Claim button disappears, Claimed ✓ badge renders
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('pet-adventure-claim-btn')),
          220,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('pet-adventure-claim-btn')));
        await tester.pumpAndSettle();

        expect(petCtrl.adventureClaimCount, 1);
        expect(find.text('Adventure Postcard 📮'), findsOneWidget);

        await tester.tap(find.text('Collect & Save to Diary'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('pet-adventure-claim-btn')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('pet-adventure-claimed-badge')),
          findsOneWidget,
        );
      },
    );
  });

  group(
    'Monthsary Hide Until Monthsary Day (server-masked surprise state)',
    () {
      test(
        'Creator vs Partner visibility before, on, and after targetDate',
        () {
          final targetDate = DateTime(2026, 12, 30);
          final beforeDay = DateTime(2026, 12, 27);
          final onDay = DateTime(2026, 12, 30);

          // Partner receives server-masked payload before target date
          final partnerMasked = MonthsaryItem.fromJson({
            'id': 'gift-1',
            'entry_id': 'entry-1',
            'couple_id': 'couple-1',
            'item_type': 'gift_note',
            'title': 'Surprise Gift 🎁',
            'url': null,
            'storage_path': null,
            'note': null,
            'is_done': false,
            'created_by': 'user-creator',
            'created_at': '2026-12-27T10:00:00Z',
            'is_hidden_until_day': true,
            'revealed_early_at': null,
            'is_locked_surprise': true,
            'unlock_date': '2026-12-30',
            'creator_nickname': 'Yuri',
          });

          expect(
            partnerMasked.isLockedForViewer(
              targetDate: targetDate,
              currentUserId: 'user-partner',
              now: beforeDay,
            ),
            isTrue,
          );
          expect(partnerMasked.note, isNull);
          expect(partnerMasked.url, isNull);

          // Creator sees full gift + hidden badge before target date
          final creatorView = MonthsaryItem.fromJson({
            'id': 'gift-1',
            'entry_id': 'entry-1',
            'couple_id': 'couple-1',
            'item_type': 'gift_note',
            'title': 'Secret Concert Tickets',
            'url': 'https://tickets.example.com',
            'storage_path': null,
            'note': 'Front row seats!',
            'is_done': false,
            'created_by': 'user-creator',
            'created_at': '2026-12-27T10:00:00Z',
            'is_hidden_until_day': true,
            'revealed_early_at': null,
            'is_locked_surprise': false,
            'unlock_date': '2026-12-30',
            'creator_nickname': 'Yuri',
          });

          expect(
            creatorView.isLockedForViewer(
              targetDate: targetDate,
              currentUserId: 'user-creator',
              now: beforeDay,
            ),
            isFalse,
          );
          expect(
            creatorView.isHiddenCreatorPreview(
              targetDate: targetDate,
              currentUserId: 'user-creator',
              now: beforeDay,
            ),
            isTrue,
          );

          // On target date -> unlocked cleanly for both
          expect(
            creatorView.isHiddenCreatorPreview(
              targetDate: targetDate,
              currentUserId: 'user-creator',
              now: onDay,
            ),
            isFalse,
          );
          expect(
            creatorView.isLockedForViewer(
              targetDate: targetDate,
              currentUserId: 'user-partner',
              now: onDay,
            ),
            isFalse,
          );

          // Revealed early -> unlocked cleanly before target date
          final revealed = creatorView.copyWith(
            revealedEarlyAt: DateTime.utc(2026, 12, 27, 12),
          );
          expect(
            revealed.isHiddenCreatorPreview(
              targetDate: targetDate,
              currentUserId: 'user-creator',
              now: beforeDay,
            ),
            isFalse,
          );
          expect(
            revealed.isLockedForViewer(
              targetDate: targetDate,
              currentUserId: 'user-partner',
              now: beforeDay,
            ),
            isFalse,
          );
        },
      );

      testWidgets(
        'MonthsaryHubScreen renders mystery box for partner and Hidden badge + Reveal Early menu for creator',
        (tester) async {
          final today = MonthsaryMath.dateOnly(DateTime.now());
          final anniversary = DateTime(
            today.year,
            today.month,
            today.day,
          ).subtract(const Duration(days: 20));
          final nextInfo = MonthsaryMath.nextMonthsary(anniversary);
          final entry = MonthsaryEntry(
            id: 'entry-upcoming',
            coupleId: 'couple-1',
            monthNumber: nextInfo.monthNumber,
            targetDate: nextInfo.targetDate,
            createdAt: DateTime.now().toUtc(),
            updatedAt: DateTime.now().toUtc(),
          );

          final creatorGift = MonthsaryItem(
            id: 'gift-creator',
            entryId: entry.id,
            coupleId: 'couple-1',
            itemType: MonthsaryItemType.giftNote,
            title: 'Secret Handmade Album',
            note: 'Wrapped in pink ribbon',
            createdBy: 'user-me',
            createdAt: DateTime.now().toUtc(),
            isHiddenUntilDay: true,
            isLockedSurprise: false,
            unlockDate: nextInfo.targetDate,
            creatorNickname: 'Yuri',
          );

          final partnerLockedGift = MonthsaryItem(
            id: 'gift-partner-locked',
            entryId: entry.id,
            coupleId: 'couple-1',
            itemType: MonthsaryItemType.giftNote,
            title: 'Surprise Gift 🎁',
            createdBy: 'user-partner',
            createdAt: DateTime.now().toUtc(),
            isHiddenUntilDay: true,
            isLockedSurprise: true,
            unlockDate: nextInfo.targetDate,
            creatorNickname: 'Yue',
          );

          final itemsCtrl = _StubMonthsaryItemsController([
            creatorGift,
            partnerLockedGift,
          ]);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                coupleSessionProvider.overrideWith(
                  () => _StubSessionController(
                    _pairedSession(anniversaryDate: anniversary),
                  ),
                ),
                monthsaryEntriesProvider.overrideWith(
                  () => _StubMonthsaryEntriesController([entry]),
                ),
                monthsaryItemsProvider.overrideWith(() => itemsCtrl),
                signedMediaUrlProvider.overrideWith((ref, path) async => null),
              ],
              child: MaterialApp(
                theme: DearlyThemeId.strawberryMilk.toThemeData(
                  graphicsQuality: GraphicsQuality.lite,
                ),
                home: const MonthsaryHubScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Creator sees full gift + Hidden until <Date> pill
          expect(find.text('Secret Handmade Album'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('monthsary-hidden-badge-gift-creator')),
            findsOneWidget,
          );

          // Partner's hidden gift renders as wrapped mystery box
          expect(
            find.byKey(
              const ValueKey('monthsary-locked-gift-gift-partner-locked'),
            ),
            findsOneWidget,
          );
          expect(find.text('Surprise Gift from Yue'), findsOneWidget);

          expect(find.textContaining('Unlocks '), findsOneWidget);
          expect(find.text('Tap to Unwrap 🎀'), findsNothing);

          // Creator taps menu -> Reveal Early -> confirms -> unlocks
          await tester.tap(
            find.byKey(const ValueKey('monthsary-gift-menu-gift-creator')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Reveal Early'));
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(FilledButton, 'Reveal Early'));
          await tester.pumpAndSettle();

          expect(itemsCtrl.revealedIds, ['gift-creator']);
          expect(
            find.byKey(const ValueKey('monthsary-hidden-badge-gift-creator')),
            findsNothing,
          );

          // Add Gift sheet includes "Hide until Monthsary Day 🎁" switch
          await tester.tap(find.widgetWithText(TextButton, 'Add'));
          await tester.pumpAndSettle();
          expect(find.text('Hide until Monthsary Day 🎁'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('monthsary-hide-until-day-switch')),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    '360dp gift waits for server, unwraps once and keeps title clear of controls',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime.now();
      final anniversary = now.subtract(const Duration(days: 20));
      final next = MonthsaryMath.nextMonthsary(anniversary);
      final entry = MonthsaryEntry(
        id: 'e',
        coupleId: 'couple-1',
        monthNumber: next.monthNumber,
        targetDate: next.targetDate,
        createdAt: now,
        updatedAt: now,
      );
      const title = 'I bought 2 bloxfruit game passes for us to try together';
      final masked = MonthsaryItem(
        id: 'gift',
        entryId: entry.id,
        coupleId: 'couple-1',
        itemType: MonthsaryItemType.giftLink,
        title: title,
        url: 'https://example.org',
        createdBy: 'user-partner',
        createdAt: now,
        unlockDate: MonthsaryMath.dateOnly(now),
        isLockedSurprise: true,
        isHiddenUntilDay: true,
      );
      final items = _StubMonthsaryItemsController([masked]);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            coupleSessionProvider.overrideWith(
              () => _StubSessionController(
                _pairedSession(anniversaryDate: anniversary),
              ),
            ),
            monthsaryEntriesProvider.overrideWith(
              () => _StubMonthsaryEntriesController([entry]),
            ),
            monthsaryItemsProvider.overrideWith(() => items),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.midnightLavender.toThemeData(
              graphicsQuality: GraphicsQuality.balanced,
            ),
            home: const MonthsaryHubScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final unwrap = find.text('Tap to Unwrap 🎀');
      await tester.ensureVisible(unwrap);
      await tester.tap(unwrap);
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing);
      expect(find.byTooltip('Open gift link'), findsNothing);
      expect(unwrap, findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      items.refreshedItems = [masked.copyWith(isLockedSurprise: false)];
      await tester.tap(unwrap);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(
        find.descendant(
          of: find.byType(CozyCelebration),
          matching: find.byType(SlideTransition),
        ),
        findsNWidgets(6),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gift Link'), findsOneWidget);
      expect(tester.widget<Text>(find.text(title)).maxLines, 3);
      final bounds = tester.getRect(find.text(title));
      expect(bounds.width, greaterThan(220));
      for (final action in ['Open gift link', 'Delete gift']) {
        final rect = tester.getRect(find.byTooltip(action));
        expect(rect.bottom, lessThan(bounds.top));
        expect(rect.width, greaterThanOrEqualTo(48));
      }
      for (final section in ['Photos', 'Plan', 'Gifts', 'Photos', 'Gifts']) {
        await tester.ensureVisible(find.text(section));
        await tester.tap(find.text(section));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        final fades = tester.widgetList<FadeTransition>(
          find.descendant(
            of: find.byType(CozyEntrance),
            matching: find.byType(FadeTransition),
          ),
        );
        expect(fades.any((f) => f.opacity.value < 1), isTrue, reason: section);
        await tester.pumpAndSettle();
      }
      expect(unwrap, findsNothing);
      expect(find.text(title), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  group(
    'Community Moderation, Report Validation, Developer Inbox & Delete Account',
    () {
      test('CommunityReportValidator validates reason & max 500 char note', () {
        expect(CommunityReportValidator.isValid(reason: null), isFalse);
        expect(
          CommunityReportValidator.isValid(
            reason: CommunityReportReason.spam,
            details: '',
          ),
          isTrue,
        );
        expect(
          CommunityReportValidator.isValid(
            reason: CommunityReportReason.harassment,
            details: 'a' * 500,
          ),
          isTrue,
        );
        expect(
          CommunityReportValidator.isValid(
            reason: CommunityReportReason.other,
            details: 'a' * 501,
          ),
          isFalse,
        );
      });

      testWidgets(
        'ReportCommunitySheet validates reason selection and submits reason + note',
        (tester) async {
          tester.view.physicalSize = const Size(360, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          CommunityReportReason? submittedReason;
          String? submittedDetails;

          await tester.pumpWidget(
            MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: () => ReportCommunitySheet.show(
                        context,
                        targetType: CommunityReportTargetType.post,
                        previewText: 'Spammy link post',
                        onSubmit: (reason, details) async {
                          submittedReason = reason;
                          submittedDetails = details;
                        },
                      ),
                      child: const Text('Open Report'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Open Report'));
          await tester.pumpAndSettle();

          // Submitting without reason shows error
          await tester.tap(find.byKey(const ValueKey('report-submit-btn')));
          await tester.pump();
          expect(find.textContaining('Please pick a reason'), findsOneWidget);
          expect(submittedReason, isNull);

          // Select Spam + enter note -> submits cleanly
          await tester.tap(find.byKey(const ValueKey('report-reason-spam')));
          await tester.pump();
          await tester.enterText(
            find.byKey(const ValueKey('report-details-field')),
            'Repeated promo links',
          );
          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          await tester.pumpAndSettle();
          final submit = find.byKey(const ValueKey('report-submit-btn'));
          expect(tester.getRect(submit).bottom, lessThanOrEqualTo(440));
          await tester.tap(submit);
          await tester.pumpAndSettle();

          expect(submittedReason, CommunityReportReason.spam);
          expect(submittedDetails, 'Repeated promo links');
        },
      );

      testWidgets(
        'Developer sees Report + red Mod Delete on public Community posts; non-developer only sees Report; private Memories hide both',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          final prefs = await SharedPreferences.getInstance();
          final publicPost = MemoryPost(
            id: 'pub-1',
            coupleId: 'couple-other',
            authorId: 'user-other',
            caption: 'Public sunny picnic',
            visibility: MemoryVisibility.public,
            memoryDate: DateTime(2026, 12, 26),
            createdAt: DateTime.utc(2026, 12, 26),
          );
          final feed = MemoriesFeedState(
            posts: [publicPost],
            authorsById: const {
              'user-other': MemoryAuthor(
                id: 'user-other',
                nickname: 'MochiPal',
              ),
            },
          );

          Future<void> pumpCommunity({required bool isDeveloper}) async {
            await tester.pumpWidget(
              ProviderScope(
                key: ValueKey('community-scope-$isDeveloper'),
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(prefs),
                  coupleSessionProvider.overrideWith(
                    () => _StubSessionController(_pairedSession()),
                  ),
                  memoriesProvider.overrideWith(
                    () => _StubMemoriesController(feed),
                  ),
                  isAppDeveloperProvider.overrideWith((_) async => isDeveloper),
                ],
                child: MaterialApp(
                  theme: DearlyThemeId.strawberryMilk.toThemeData(
                    graphicsQuality: GraphicsQuality.lite,
                  ),
                  home: const CommunityScreen(),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          // 1) Non-developer -> Report visible, Mod Delete hidden
          await pumpCommunity(isDeveloper: false);
          await tester.tap(
            find.byKey(const ValueKey('post-options-menu-pub-1')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Report'), findsOneWidget);
          expect(find.text('Mod Delete'), findsNothing);

          // Close menu
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();

          // 2) Developer -> BOTH Report and Mod Delete visible
          await pumpCommunity(isDeveloper: true);
          await tester.tap(
            find.byKey(const ValueKey('post-options-menu-pub-1')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Report'), findsOneWidget);
          expect(find.text('Mod Delete'), findsOneWidget);

          // 3) Private MemoryPostCard -> NEVER renders Report or Mod Delete
          final privatePost = MemoryPost(
            id: 'priv-1',
            coupleId: 'couple-1',
            authorId: 'user-me',
            caption: 'Private date night',
            visibility: MemoryVisibility.private,
            memoryDate: DateTime(2026, 12, 26),
            createdAt: DateTime.utc(2026, 12, 26),
          );
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                coupleSessionProvider.overrideWith(
                  () => _StubSessionController(_pairedSession()),
                ),
              ],
              child: MaterialApp(
                theme: DearlyThemeId.strawberryMilk.toThemeData(
                  graphicsQuality: GraphicsQuality.lite,
                ),
                home: Scaffold(
                  body: MemoryPostCard(
                    post: privatePost,
                    author: const MemoryAuthor(id: 'user-me', nickname: 'Yuri'),
                    myUserId: 'user-me',
                    comments: const [],
                    reactions: const [],
                    onToggleReaction: (_) {},
                    onOpenComments: () {},
                    onDelete: () {},
                    onReport: () {},
                    onModDelete: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('post-options-menu-priv-1')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Delete'), findsOneWidget);
          expect(find.text('Report'), findsNothing);
          expect(find.text('Mod Delete'), findsNothing);
        },
      );

      testWidgets(
        'DeveloperFeedbackScreen shows Community Reports tab with Dismiss & Mod Delete actions',
        (tester) async {
          tester.view.physicalSize = const Size(360, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final reportsCtrl = _StubDeveloperReportsController([
            CommunityReportItem(
              id: 'rep-1',
              reporterId: 'user-partner',
              reporterNickname: 'Yue',
              targetType: CommunityReportTargetType.post,
              postId: 'pub-99',
              reason: CommunityReportReason.spam,
              details: 'Promo spam link',
              status: CommunityReportStatus.open,
              createdAt: DateTime.utc(2026, 12, 27),
              targetPreview: 'Buy cheap followers here!',
              targetAuthorNickname: 'Spammer',
              targetExists: true,
            ),
          ]);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                isAppDeveloperProvider.overrideWith((_) async => true),
                developerFeedbackProvider.overrideWith(
                  () => _StubDeveloperFeedbackController(const []),
                ),
                developerCommunityReportsProvider.overrideWith(
                  () => reportsCtrl,
                ),
              ],
              child: MaterialApp(
                theme: DearlyThemeId.strawberryMilk.toThemeData(
                  graphicsQuality: GraphicsQuality.lite,
                ),
                home: const DeveloperFeedbackScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Feedback'), findsOneWidget);
          expect(find.text('Community Reports'), findsOneWidget);

          await tester.tap(find.text('Community Reports'));
          await tester.pumpAndSettle();

          expect(find.text('Buy cheap followers here!'), findsOneWidget);
          expect(find.text('View Post'), findsOneWidget);
          expect(find.text('Dismiss'), findsOneWidget);

          final modDeleteBtn = find.byKey(
            const ValueKey('report-mod-delete-rep-1'),
          );
          await tester.ensureVisible(modDeleteBtn);
          await tester.pumpAndSettle();
          await tester.tap(modDeleteBtn);
          await tester.pumpAndSettle();
          expect(find.text('Remove this post?'), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          expect(reportsCtrl.modDeletedReportIds, isEmpty);
          await tester.tap(modDeleteBtn);
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(FilledButton, 'Mod Delete').last,
          );
          await tester.pumpAndSettle();

          expect(reportsCtrl.modDeletedReportIds, ['rep-1']);
        },
      );

      testWidgets(
        'SettingsScreen displays Delete Account under Danger Zone requiring DELETE confirmation',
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
                pendingUnlinkProvider.overrideWith(
                  _StubPendingUnlinkController.new,
                ),
                isAppDeveloperProvider.overrideWith((_) async => false),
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

          final scrollable = find.byType(Scrollable).first;
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('settings-delete-account-row')),
            260,
            scrollable: scrollable,
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey('settings-delete-account-row')),
          );
          await tester.pumpAndSettle();

          expect(find.text('Delete Account Permanently?'), findsOneWidget);

          FilledButton confirmBtn() => tester.widget<FilledButton>(
            find.byKey(const ValueKey('delete-account-confirm-btn')),
          );
          expect(confirmBtn().onPressed, isNull);

          await tester.enterText(
            find.byKey(const ValueKey('delete-account-confirm-field')),
            'DELETE',
          );
          await tester.pump();
          expect(confirmBtn().onPressed, isNotNull);
        },
      );
    },
  );

  group('CozyEntrance replayable tab & section animations', () {
    testWidgets(
      'CozyEntrance replays fade+slide when CozyReplayScope token increments and stays instant on Lite',
      (tester) async {
        double currentOpacity() => tester
            .widget<FadeTransition>(
              find.descendant(
                of: find.byType(CozyEntrance),
                matching: find.byType(FadeTransition),
              ),
            )
            .opacity
            .value;

        Future<void> pumpScoped({
          required int token,
          required GraphicsQuality quality,
        }) => tester.pumpWidget(
          MaterialApp(
            themeAnimationDuration: Duration.zero,
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: quality,
            ),
            home: Scaffold(
              body: CozyReplayScope(
                token: token,
                child: const CozyEntrance(child: Text('Animated Section')),
              ),
            ),
          ),
        );

        // 1) Balanced: plays on initial mount -> settles to 1.0
        await pumpScoped(token: 0, quality: GraphicsQuality.balanced);
        await tester.pump(const Duration(milliseconds: 60));
        expect(currentOpacity(), lessThan(1.0));
        await tester.pumpAndSettle();
        expect(currentOpacity(), 1.0);

        // 2) Increment replayToken -> smoothly replays from < 1.0 back to 1.0
        await pumpScoped(token: 1, quality: GraphicsQuality.balanced);
        await tester.pump(const Duration(milliseconds: 50));
        expect(currentOpacity(), lessThan(1.0));
        await tester.pumpAndSettle();
        expect(currentOpacity(), 1.0);

        // 3) Lite: incrementing replayToken stays completely instant (1.0)
        await pumpScoped(token: 2, quality: GraphicsQuality.lite);
        expect(currentOpacity(), 1.0);
        await pumpScoped(token: 3, quality: GraphicsQuality.lite);
        expect(currentOpacity(), 1.0);
      },
    );
  });
}
