import 'dart:math';

import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/features/decide/decide_screen.dart';
import 'package:dearly/features/decide/domain/decide_models.dart';
import 'package:dearly/features/decide/presentation/decide_providers.dart';
import 'package:dearly/features/decide/presentation/widgets/match_celebration_sheet.dart';
import 'package:dearly/features/decide/presentation/widgets/tiebreaker_wheel_modal.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSessionController extends CoupleSessionController {
  _FakeSessionController(this._session);
  final CoupleSessionState _session;

  @override
  Future<CoupleSessionState> build() async => _session;
}

class _FakeCardsController extends DecideCardsController {
  _FakeCardsController(this._initial);
  final List<DecideCard> _initial;
  int _counter = 0;

  @override
  Future<List<DecideCard>> build() async => _initial;

  @override
  Future<DecideCard> addCard({
    required DecideCategory category,
    required String title,
    String? subtitle,
    required String emoji,
    String? vibeTag,
  }) async {
    final created = DecideCard(
      id: 'custom-${++_counter}',
      coupleId: 'c1',
      category: category,
      title: title,
      subtitle: subtitle?.isEmpty == true ? null : subtitle,
      emoji: emoji,
      vibeTag: vibeTag,
      isPreset: false,
      createdBy: 'me',
      createdAt: DateTime.now().toUtc(),
    );
    final current = state.asData?.value ?? const <DecideCard>[];
    state = AsyncData([created, ...current]);
    return created;
  }

  @override
  Future<void> archiveCard(String cardId, {bool archived = true}) async {
    final current = state.asData?.value ?? const <DecideCard>[];
    state = AsyncData([
      for (final card in current)
        if (card.id == cardId) card.copyWith(isArchived: archived) else card,
    ]);
  }

  @override
  Future<void> deleteCard(String cardId) async {
    final current = state.asData?.value ?? const <DecideCard>[];
    state = AsyncData(current.where((c) => c.id != cardId).toList());
  }
}

class _FakeSwipesController extends DecideSwipesController {
  _FakeSwipesController(
    this._initial, {
    this.partnerLikedCardIds = const {},
  });

  final List<DecideSwipe> _initial;
  final Set<String> partnerLikedCardIds;

  @override
  Future<List<DecideSwipe>> build() async => _initial;

  @override
  Future<DecideSwipeResult> swipeCard({
    required DecideCard card,
    required bool liked,
  }) async {
    final swipe = DecideSwipe(
      id: 's-${card.id}-me',
      coupleId: card.coupleId,
      cardId: card.id,
      userId: 'me',
      liked: liked,
      swipedAt: DateTime.now().toUtc(),
    );
    final current = state.asData?.value ?? const <DecideSwipe>[];
    state = AsyncData([
      swipe,
      for (final s in current)
        if (!(s.cardId == card.id && s.userId == 'me')) s,
    ]);

    final matched = liked && partnerLikedCardIds.contains(card.id);
    final matchId = matched ? 'm-${card.id}' : null;

    ref
        .read(decideUndoStackProvider.notifier)
        .push(
          DecideUndoRecord(
            card: card,
            liked: liked,
            createdMatchId: matchId,
          ),
        );

    if (matched && matchId != null) {
      final match = DecideMatch(
        id: matchId,
        coupleId: card.coupleId,
        cardId: card.id,
        matchedAt: DateTime.now().toUtc(),
      );
      ref.read(decideMatchesProvider.notifier).upsertLocalMatch(match);
      ref.read(latestDecideMatchProvider.notifier).notifyMatch(match);
    }

    return DecideSwipeResult(matched: matched, matchId: matchId);
  }

  @override
  Future<DecideCard?> undoLastSwipe() async {
    final record = ref.read(decideUndoStackProvider.notifier).pop();
    if (record == null) return null;
    final current = state.asData?.value ?? const <DecideSwipe>[];
    state = AsyncData(
      current
          .where((s) => !(s.cardId == record.card.id && s.userId == 'me'))
          .toList(),
    );
    if (record.createdMatchId != null) {
      await ref
          .read(decideMatchesProvider.notifier)
          .removeMatch(record.createdMatchId!);
    }
    return record.card;
  }

  @override
  Future<int> resetPassedInCategory(DecideCategory? category) async {
    final cards = ref.read(decideCardsProvider).asData?.value ?? const [];
    final current = state.asData?.value ?? const <DecideSwipe>[];
    final passedIds = DecideQueueFilter.passedCardIds(
      cards: cards,
      swipes: current,
      myUserId: 'me',
      categoryFilter: category,
    );
    final idSet = passedIds.toSet();
    state = AsyncData(
      current
          .where((s) => !(s.userId == 'me' && !s.liked && idSet.contains(s.cardId)))
          .toList(),
    );
    return passedIds.length;
  }
}

class _FakeMatchesController extends DecideMatchesController {
  _FakeMatchesController(this._initial);
  final List<DecideMatch> _initial;

  @override
  Future<List<DecideMatch>> build() async => _initial;

  @override
  Future<void> toggleCompleted(DecideMatch match) async {
    final current = state.asData?.value ?? const <DecideMatch>[];
    final nextDone = !match.isCompleted;
    final updated = match.copyWith(
      isCompleted: nextDone,
      completedAt: nextDone ? DateTime.now().toUtc() : null,
      clearCompletedAt: !nextDone,
    );
    state = AsyncData([
      updated,
      for (final m in current)
        if (m.id != match.id) m,
    ]);
  }

  @override
  Future<void> removeMatch(String matchId) async {
    final current = state.asData?.value ?? const <DecideMatch>[];
    state = AsyncData(current.where((m) => m.id != matchId).toList());
  }
}

CoupleSessionState _sampleSession() {
  return CoupleSessionState(
    profile: const UserProfile(
      id: 'me',
      nickname: 'Mochi',
      coupleId: 'c1',
      onboardingCompleted: true,
    ),
    partnerProfile: const UserProfile(
      id: 'partner',
      nickname: 'Peachy',
      coupleId: 'c1',
      onboardingCompleted: true,
    ),
    couple: CoupleSpace(
      id: 'c1',
      partnerAId: 'me',
      partnerBId: 'partner',
      coupleType: CoupleType.dating,
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase 3 model parsing & match state', () {
    test('DecideCategory maps all db values and falls back safely', () {
      expect(DecideCategory.fromDbValue('food'), DecideCategory.food);
      expect(DecideCategory.fromDbValue('movie'), DecideCategory.movie);
      expect(DecideCategory.fromDbValue('date'), DecideCategory.date);
      expect(DecideCategory.fromDbValue('unknown'), DecideCategory.date);
    });

    test('DecideCard.fromJson trims text, handles blank optionals and default emoji', () {
      final card = DecideCard.fromJson({
        'id': 'card-1',
        'couple_id': 'c1',
        'category': 'food',
        'title': '  Ramen Night  ',
        'subtitle': '  Warm broth  ',
        'emoji': '',
        'vibe_tag': '  Cozy ',
        'is_preset': true,
        'is_archived': false,
        'created_by': null,
        'created_at': '2026-12-23T10:00:00Z',
      });

      expect(card.category, DecideCategory.food);
      expect(card.title, 'Ramen Night');
      expect(card.subtitle, 'Warm broth');
      expect(card.emoji, '✨');
      expect(card.vibeTag, 'Cozy');
      expect(card.isPreset, isTrue);
      expect(card.hasSubtitle, isTrue);
      expect(card.hasVibeTag, isTrue);

      final blankOptionals = DecideCard.fromJson({
        'id': 'card-2',
        'couple_id': 'c1',
        'category': 'movie',
        'title': 'Ghibli',
        'subtitle': '   ',
        'vibe_tag': ' ',
        'created_at': '2026-12-23T10:00:00Z',
      });
      expect(blankOptionals.subtitle, isNull);
      expect(blankOptionals.vibeTag, isNull);
      expect(blankOptionals.hasSubtitle, isFalse);
      expect(blankOptionals.hasVibeTag, isFalse);
    });

    test('DecideSwipe, DecideMatch, and DecideSwipeResult parse accurately', () {
      final swipe = DecideSwipe.fromJson({
        'id': 'sw-1',
        'couple_id': 'c1',
        'card_id': 'card-1',
        'user_id': 'me',
        'liked': true,
        'swiped_at': '2026-12-23T11:00:00Z',
      });
      expect(swipe.liked, isTrue);
      expect(swipe.cardId, 'card-1');

      final activeMatch = DecideMatch.fromJson({
        'id': 'm-1',
        'couple_id': 'c1',
        'card_id': 'card-1',
        'matched_at': '2026-12-23T11:05:00Z',
        'is_completed': false,
        'completed_at': null,
      });
      expect(activeMatch.isCompleted, isFalse);
      expect(activeMatch.completedAt, isNull);

      final doneMatch = DecideMatch.fromJson({
        'id': 'm-2',
        'couple_id': 'c1',
        'card_id': 'card-2',
        'matched_at': '2026-12-23T11:05:00Z',
        'is_completed': true,
        'completed_at': '2026-12-23T12:00:00Z',
      });
      expect(doneMatch.isCompleted, isTrue);
      expect(doneMatch.completedAt, isNotNull);

      final matchedRpc = DecideSwipeResult.fromRpc({
        'matched': true,
        'match_id': 'm-1',
      });
      expect(matchedRpc.matched, isTrue);
      expect(matchedRpc.matchId, 'm-1');

      final noMatchRpc = DecideSwipeResult.fromRpc({
        'matched': false,
        'match_id': null,
      });
      expect(noMatchRpc.matched, isFalse);
      expect(noMatchRpc.matchId, isNull);
    });

    test('resolveMatches joins cards, drops orphans, and puts active first', () {
      final t1 = DateTime.utc(2026, 12, 23, 10);
      final t2 = DateTime.utc(2026, 12, 23, 11);
      final t3 = DateTime.utc(2026, 12, 23, 12);

      final cards = [
        DecideCard(
          id: 'c-food',
          coupleId: 'c1',
          category: DecideCategory.food,
          title: 'Ramen',
          createdAt: t1,
        ),
        DecideCard(
          id: 'c-movie',
          coupleId: 'c1',
          category: DecideCategory.movie,
          title: 'Ghibli',
          createdAt: t1,
        ),
      ];
      final matches = [
        DecideMatch(
          id: 'm-done',
          coupleId: 'c1',
          cardId: 'c-food',
          matchedAt: t3,
          isCompleted: true,
          completedAt: t3,
        ),
        DecideMatch(
          id: 'm-active',
          coupleId: 'c1',
          cardId: 'c-movie',
          matchedAt: t2,
          isCompleted: false,
        ),
        DecideMatch(
          id: 'm-orphan',
          coupleId: 'c1',
          cardId: 'deleted-card',
          matchedAt: t3,
        ),
      ];

      final resolved = DecideQueueFilter.resolveMatches(
        matches: matches,
        cards: cards,
      );
      expect(resolved.map((e) => e.id).toList(), ['m-active', 'm-done']);
    });
  });

  group('DecideQueueFilter', () {
    final t1 = DateTime.utc(2026, 12, 23, 9);
    final t2 = DateTime.utc(2026, 12, 23, 10);
    final t3 = DateTime.utc(2026, 12, 23, 11);

    final cards = [
      DecideCard(
        id: 'preset-food',
        coupleId: 'c1',
        category: DecideCategory.food,
        title: 'Ramen',
        isPreset: true,
        createdAt: t1,
      ),
      DecideCard(
        id: 'custom-food',
        coupleId: 'c1',
        category: DecideCategory.food,
        title: 'Korean BBQ',
        isPreset: false,
        createdAt: t2,
      ),
      DecideCard(
        id: 'archived-food',
        coupleId: 'c1',
        category: DecideCategory.food,
        title: 'Old Idea',
        isArchived: true,
        createdAt: t3,
      ),
      DecideCard(
        id: 'movie-swiped-me',
        coupleId: 'c1',
        category: DecideCategory.movie,
        title: 'Rom-Com',
        isPreset: true,
        createdAt: t1,
      ),
      DecideCard(
        id: 'date-swiped-partner-only',
        coupleId: 'c1',
        category: DecideCategory.date,
        title: 'Stargazing',
        isPreset: true,
        createdAt: t2,
      ),
    ];

    final swipes = [
      DecideSwipe(
        id: 's1',
        coupleId: 'c1',
        cardId: 'movie-swiped-me',
        userId: 'me',
        liked: false,
        swipedAt: t2,
      ),
      DecideSwipe(
        id: 's2',
        coupleId: 'c1',
        cardId: 'date-swiped-partner-only',
        userId: 'partner',
        liked: true,
        swipedAt: t2,
      ),
      DecideSwipe(
        id: 's3',
        coupleId: 'c1',
        cardId: 'archived-food',
        userId: 'me',
        liked: false,
        swipedAt: t2,
      ),
    ];

    test('excludes archived & own swipes, keeps partner-only swipes, prioritizes custom', () {
      final allQueue = DecideQueueFilter.buildQueue(
        cards: cards,
        swipes: swipes,
        myUserId: 'me',
      );
      expect(
        allQueue.map((c) => c.id).toList(),
        ['custom-food', 'date-swiped-partner-only', 'preset-food'],
      );

      final foodQueue = DecideQueueFilter.buildQueue(
        cards: cards,
        swipes: swipes,
        myUserId: 'me',
        categoryFilter: DecideCategory.food,
      );
      expect(foodQueue.map((c) => c.id).toList(), ['custom-food', 'preset-food']);

      final movieQueue = DecideQueueFilter.buildQueue(
        cards: cards,
        swipes: swipes,
        myUserId: 'me',
        categoryFilter: DecideCategory.movie,
      );
      expect(movieQueue, isEmpty);
    });

    test('passedCardIds finds only own non-archived passed cards in category', () {
      final passedAll = DecideQueueFilter.passedCardIds(
        cards: cards,
        swipes: swipes,
        myUserId: 'me',
      );
      expect(passedAll, ['movie-swiped-me']);

      final passedMovies = DecideQueueFilter.passedCardIds(
        cards: cards,
        swipes: swipes,
        myUserId: 'me',
        categoryFilter: DecideCategory.movie,
      );
      expect(passedMovies, ['movie-swiped-me']);

      final passedFood = DecideQueueFilter.passedCardIds(
        cards: cards,
        swipes: swipes,
        myUserId: 'me',
        categoryFilter: DecideCategory.food,
      );
      expect(passedFood, isEmpty);
    });
  });

  group('Undo stack & TiebreakerPicker', () {
    test('DecideUndoStackNotifier pushes, deduplicates, and pops in LIFO order', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final now = DateTime.now().toUtc();
      final cardA = DecideCard(
        id: 'a',
        coupleId: 'c1',
        category: DecideCategory.food,
        title: 'Sushi',
        createdAt: now,
      );
      final cardB = DecideCard(
        id: 'b',
        coupleId: 'c1',
        category: DecideCategory.date,
        title: 'Picnic',
        createdAt: now,
      );

      final notifier = container.read(decideUndoStackProvider.notifier);
      notifier.push(DecideUndoRecord(card: cardA, liked: false));
      notifier.push(DecideUndoRecord(card: cardB, liked: true, createdMatchId: 'm-b'));
      expect(container.read(decideUndoStackProvider).length, 2);

      final popped1 = notifier.pop();
      expect(popped1?.card.id, 'b');
      expect(popped1?.createdMatchId, 'm-b');

      final popped2 = notifier.pop();
      expect(popped2?.card.id, 'a');
      expect(notifier.pop(), isNull);
    });

    test('TiebreakerPicker selects deterministically among active matches only', () {
      final now = DateTime.now().toUtc();
      final entries = [
        DecideMatchEntry(
          match: DecideMatch(
            id: 'm1',
            coupleId: 'c1',
            cardId: 'c1',
            matchedAt: now,
            isCompleted: true,
          ),
          card: DecideCard(
            id: 'c1',
            coupleId: 'c1',
            category: DecideCategory.food,
            title: 'Done Ramen',
            createdAt: now,
          ),
        ),
        DecideMatchEntry(
          match: DecideMatch(
            id: 'm2',
            coupleId: 'c1',
            cardId: 'c2',
            matchedAt: now,
            isCompleted: false,
          ),
          card: DecideCard(
            id: 'c2',
            coupleId: 'c1',
            category: DecideCategory.food,
            title: 'Active Pizza',
            createdAt: now,
          ),
        ),
        DecideMatchEntry(
          match: DecideMatch(
            id: 'm3',
            coupleId: 'c1',
            cardId: 'c3',
            matchedAt: now,
            isCompleted: false,
          ),
          card: DecideCard(
            id: 'c3',
            coupleId: 'c1',
            category: DecideCategory.date,
            title: 'Active Arcade',
            createdAt: now,
          ),
        ),
      ];

      expect(() => TiebreakerPicker.pickIndex(0), throwsArgumentError);
      expect(
        TiebreakerPicker.pickActiveMatch([entries.first], random: Random(1)),
        isNull,
      );

      final firstPick = TiebreakerPicker.pickActiveMatch(
        entries,
        random: Random(42),
      );
      final secondPick = TiebreakerPicker.pickActiveMatch(
        entries,
        random: Random(42),
      );
      expect(firstPick, isNotNull);
      expect(firstPick!.isCompleted, isFalse);
      expect(firstPick.id, secondPick!.id);
    });

    test('TiebreakerPicker.sampleWheelEntries caps at 12 active slices deterministically', () {
      final now = DateTime.now().toUtc();
      final entries = [
        for (var i = 0; i < 16; i++)
          DecideMatchEntry(
            match: DecideMatch(
              id: 'm-$i',
              coupleId: 'c1',
              cardId: 'c-$i',
              matchedAt: now,
              isCompleted: i == 0, // 1 completed, 15 active
            ),
            card: DecideCard(
              id: 'c-$i',
              coupleId: 'c1',
              category: DecideCategory.food,
              title: 'Idea $i',
              emoji: '🍜',
              createdAt: now,
            ),
          ),
      ];

      final sampled1 = TiebreakerPicker.sampleWheelEntries(
        entries,
        random: Random(99),
      );
      final sampled2 = TiebreakerPicker.sampleWheelEntries(
        entries,
        random: Random(99),
      );

      expect(sampled1.length, TiebreakerPicker.maxWheelSlices);
      expect(sampled1.every((e) => !e.isCompleted), isTrue);
      expect(sampled1.map((e) => e.id).toSet().length, 12);
      expect(
        sampled1.map((e) => e.id).toList(),
        sampled2.map((e) => e.id).toList(),
      );
    });

    test('Wheel wedge colors harmonize and never collide adjacently across all 4 themes', () {
      for (final themeId in DearlyThemeId.values) {
        final colors = TiebreakerWheelModal.sliceColorsFor(themeId.palette);
        expect(colors.length, greaterThanOrEqualTo(4));
        expect(colors.toSet().length, colors.length);

        for (var total = 2; total <= TiebreakerPicker.maxWheelSlices; total++) {
          final assigned = [
            for (var i = 0; i < total; i++)
              TiebreakerWheelModal.sliceColorAt(i, total, colors),
          ];
          for (var i = 0; i < total; i++) {
            final next = (i + 1) % total;
            expect(
              assigned[i],
              isNot(equals(assigned[next])),
              reason:
                  'Adjacent slices $i and $next collided for ${themeId.id} (total=$total)',
            );
          }
        }
      }
    });

    test('MatchCelebrationSheet burst stays within budget shape limit (<= 16)', () {
      expect(MatchCelebrationSheet.burstShapeCount, lessThanOrEqualTo(16));
      expect(MatchCelebrationSheet.burstShapeCount, greaterThan(0));
    });
  });

  group('DecideScreen widget interactions', () {
    testWidgets('Pass, Undo, Like match banner, Matches Done/Reopen, and Add Idea', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now().toUtc();
      final cards = [
        DecideCard(
          id: 'card-1',
          coupleId: 'c1',
          category: DecideCategory.food,
          title: 'Ramen & Gyoza Night',
          subtitle: 'Rich warm broth',
          emoji: '🍜',
          vibeTag: 'Cozy',
          isPreset: true,
          createdAt: now.subtract(const Duration(minutes: 1)),
        ),
        DecideCard(
          id: 'card-2',
          coupleId: 'c1',
          category: DecideCategory.date,
          title: 'Sunset Picnic',
          subtitle: 'Golden hour snacks',
          emoji: '🧺',
          vibeTag: 'Budget',
          isPreset: true,
          createdAt: now.subtract(const Duration(minutes: 2)),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_sampleSession()),
            ),
            decideCardsProvider.overrideWith(() => _FakeCardsController(cards)),
            decideSwipesProvider.overrideWith(
              () => _FakeSwipesController(
                const [],
                partnerLikedCardIds: const {'card-1'},
              ),
            ),
            decideMatchesProvider.overrideWith(
              () => _FakeMatchesController(const []),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            home: const MediaQuery(
              data: MediaQueryData(
                disableAnimations: true,
                size: Size(390, 844),
              ),
              child: Scaffold(body: DecideScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Top card is Ramen & Gyoza Night; Spin Wheel hidden because 0 matches.
      expect(find.text('Ramen & Gyoza Night'), findsOneWidget);
      expect(find.text('Spin Wheel'), findsNothing);

      // Pass first card -> advances to Sunset Picnic.
      await tester.tap(find.byTooltip('Pass'));
      await tester.pumpAndSettle();
      expect(find.text('Ramen & Gyoza Night'), findsNothing);
      expect(find.text('Sunset Picnic'), findsOneWidget);

      // Tap Undo -> brings Ramen & Gyoza Night right back!
      await tester.tap(find.byTooltip('Undo last swipe'));
      await tester.pumpAndSettle();
      expect(find.text('Ramen & Gyoza Night'), findsOneWidget);

      // Like Ramen & Gyoza Night (partner already liked it -> mutual match!)
      await tester.tap(find.byTooltip('Like'));
      await tester.pumpAndSettle();
      expect(find.text('It’s a Match! 💕'), findsOneWidget);
      expect(find.text("Let's do it!"), findsOneWidget);
      expect(find.text('Keep swiping'), findsOneWidget);

      // Jump to Matches tab via celebration sheet CTA.
      await tester.tap(find.text("Let's do it!"));
      await tester.pumpAndSettle();
      expect(find.text('Ready to Enjoy (1)'), findsOneWidget);
      expect(find.text('Ramen & Gyoza Night'), findsOneWidget);

      // Mark match Done, then Reopen.
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Done Together (1)'), findsOneWidget);
      expect(find.text('Reopen'), findsOneWidget);

      await tester.tap(find.text('Reopen'));
      await tester.pumpAndSettle();
      expect(find.text('Ready to Enjoy (1)'), findsOneWidget);

      // Switch back to Swipe and add a custom idea.
      await tester.tap(find.text('Swipe'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add Idea'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Idea title'),
        'Matcha Soft Serve Walk',
      );
      await tester.ensureVisible(find.text('Add to Deck'));
      await tester.tap(find.text('Add to Deck'));
      await tester.pumpAndSettle();

      // Custom idea surfaces immediately at the top of the deck!
      expect(find.text('Matcha Soft Serve Walk'), findsOneWidget);
    });

    testWidgets('Shows Spin Wheel for 2+ active matches and picks a winner', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now().toUtc();
      final card1 = DecideCard(
        id: 'c1',
        coupleId: 'cp1',
        category: DecideCategory.food,
        title: 'Sushi Treat',
        emoji: '🍣',
        createdAt: now,
      );
      final card2 = DecideCard(
        id: 'c2',
        coupleId: 'cp1',
        category: DecideCategory.movie,
        title: 'Ghibli Marathon',
        emoji: '✨',
        createdAt: now,
      );
      final m1 = DecideMatch(
        id: 'm1',
        coupleId: 'cp1',
        cardId: 'c1',
        matchedAt: now,
      );
      final m2 = DecideMatch(
        id: 'm2',
        coupleId: 'cp1',
        cardId: 'c2',
        matchedAt: now.subtract(const Duration(minutes: 5)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_sampleSession()),
            ),
            decideCardsProvider.overrideWith(
              () => _FakeCardsController([card1, card2]),
            ),
            decideSwipesProvider.overrideWith(
              () => _FakeSwipesController(const []),
            ),
            decideMatchesProvider.overrideWith(
              () => _FakeMatchesController([m1, m2]),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            home: const MediaQuery(
              data: MediaQueryData(
                disableAnimations: true,
                size: Size(390, 844),
              ),
              child: Scaffold(body: DecideScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Spin Wheel button is visible in header because 2 active matches exist.
      expect(find.text('Spin Wheel'), findsOneWidget);

      // Directly open TiebreakerWheelModal with seeded Random for determinism.
      final entries = [
        DecideMatchEntry(match: m1, card: card1),
        DecideMatchEntry(match: m2, card: card2),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.strawberryMilk.toThemeData(),
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              size: Size(390, 844),
            ),
            child: Scaffold(
              body: TiebreakerWheelModal(
                activeMatches: entries,
                random: Random(7),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Spin the Wheel'));
      await tester.pumpAndSettle();

      expect(find.text('TONIGHT’S PICK ✨'), findsOneWidget);
      expect(find.text('Spin Again'), findsOneWidget);
      expect(find.text('Pick This One!'), findsOneWidget);
    });

    testWidgets('Drag-to-swipe shows YUM!/YES! & NOPE stamps and 3-card stack commits cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now().toUtc();
      final cards = [
        DecideCard(
          id: 'food-1',
          coupleId: 'c1',
          category: DecideCategory.food,
          title: 'Tacos & Churros',
          emoji: '🌮',
          createdAt: now,
        ),
        DecideCard(
          id: 'date-2',
          coupleId: 'c1',
          category: DecideCategory.date,
          title: 'Stargazing Blanket',
          emoji: '🌙',
          createdAt: now.subtract(const Duration(minutes: 1)),
        ),
        DecideCard(
          id: 'movie-3',
          coupleId: 'c1',
          category: DecideCategory.movie,
          title: 'Spirited Away',
          emoji: '🎬',
          createdAt: now.subtract(const Duration(minutes: 2)),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_sampleSession()),
            ),
            decideCardsProvider.overrideWith(() => _FakeCardsController(cards)),
            decideSwipesProvider.overrideWith(
              () => _FakeSwipesController(
                const [],
                partnerLikedCardIds: const {'date-2'},
              ),
            ),
            decideMatchesProvider.overrideWith(
              () => _FakeMatchesController(const []),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            home: const Scaffold(body: DecideScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Top card + 2 stacked preview cards are present in the tree.
      expect(find.text('Tacos & Churros'), findsOneWidget);
      expect(find.text('Stargazing Blanket'), findsOneWidget);
      expect(find.text('Spirited Away'), findsOneWidget);

      // Drag right partway on Food card -> shows YUM! stamp.
      final center = tester.getCenter(find.text('Tacos & Churros'));
      final rightGesture = await tester.startGesture(center);
      await rightGesture.moveBy(const Offset(24, 0));
      await tester.pump();
      await rightGesture.moveBy(const Offset(45, 0));
      await tester.pump();
      expect(find.text('YUM!'), findsOneWidget);

      // Release below threshold -> snaps back without committing.
      await rightGesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Tacos & Churros'), findsOneWidget);

      // Drag left past threshold -> shows NOPE stamp and commits pass.
      final leftGesture = await tester.startGesture(center);
      await leftGesture.moveBy(const Offset(-24, 0));
      await tester.pump();
      await leftGesture.moveBy(const Offset(-120, 0));
      await tester.pump();
      expect(find.text('NOPE'), findsOneWidget);
      await leftGesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Tacos & Churros'), findsNothing);

      // Now top card is Date card ('Stargazing Blanket'); drag right -> YES! & Match celebration!
      final dateCenter = tester.getCenter(find.text('Stargazing Blanket'));
      final matchGesture = await tester.startGesture(dateCenter);
      await matchGesture.moveBy(const Offset(24, 0));
      await tester.pump();
      await matchGesture.moveBy(const Offset(120, 0));
      await tester.pump();
      expect(find.text('YES!'), findsOneWidget);
      await matchGesture.up();
      await tester.pumpAndSettle();

      // Match celebration sheet appears with one-shot burst settled and Keep swiping works.
      expect(find.text('It’s a Match! 💕'), findsOneWidget);
      await tester.tap(find.text('Keep swiping'));
      await tester.pumpAndSettle();
      expect(find.text('It’s a Match! 💕'), findsNothing);
      expect(find.text('Spirited Away'), findsOneWidget);
    });

    testWidgets('TiebreakerWheelModal samples >12 matches and animates across all 4 themes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now().toUtc();
      final manyEntries = [
        for (var i = 0; i < 15; i++)
          DecideMatchEntry(
            match: DecideMatch(
              id: 'm-$i',
              coupleId: 'c1',
              cardId: 'c-$i',
              matchedAt: now.subtract(Duration(minutes: i)),
            ),
            card: DecideCard(
              id: 'c-$i',
              coupleId: 'c1',
              category: DecideCategory.values[i % DecideCategory.values.length],
              title: 'Match Spot $i',
              subtitle: 'Cozy spot #$i',
              emoji: ['🍜', '🎬', '🌙', '🍕', '🍣'][i % 5],
              vibeTag: 'Cozy',
              createdAt: now,
            ),
          ),
      ];

      for (final themeId in DearlyThemeId.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: themeId.toThemeData(),
            home: Scaffold(
              body: TiebreakerWheelModal(
                key: ValueKey(themeId),
                activeMatches: manyEntries,
                random: Random(11),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Sampled 12 of 15 active matches'),
          findsOneWidget,
        );

        await tester.tap(find.text('Spin the Wheel'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Spinning…'), findsOneWidget);

        // Full 2.8s cubic spin + bouncy winner card reveal settle cleanly.
        await tester.pumpAndSettle();
        expect(find.text('TONIGHT’S PICK ✨'), findsOneWidget);
        expect(find.text('Pick This One!'), findsOneWidget);
      }
    });
  });
}
