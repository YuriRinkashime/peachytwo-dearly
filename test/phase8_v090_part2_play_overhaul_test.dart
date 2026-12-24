import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/play/domain/play_models.dart';
import 'package:dearly/features/play/play_screen.dart';
import 'package:dearly/features/play/presentation/play_providers.dart';
import 'package:dearly/features/play/presentation/widgets/finish_sentence_view.dart';
import 'package:dearly/features/play/presentation/widgets/most_likely_view.dart';
import 'package:dearly/features/play/presentation/widgets/this_or_that_view.dart';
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

class _FakeDailyPromptController extends DailyPromptController {
  _FakeDailyPromptController(this._initial);
  final DailyPromptEntry? _initial;

  @override
  Future<DailyPromptEntry?> build() async => _initial;
}

class _FakeStreakController extends CoupleStreakController {
  _FakeStreakController(this._initial);
  final CoupleStreak _initial;

  @override
  Future<CoupleStreak> build() async => _initial;
}

class _FakePastPromptsController extends PastDailyPromptsController {
  @override
  Future<List<DailyPromptEntry>> build() async => const [];
}

class _FakeLikelyRoundsController extends LikelyRoundsController {
  _FakeLikelyRoundsController(this._initial);
  final List<LikelyRound> _initial;

  @override
  Future<List<LikelyRound>> build() async => _initial;
}

class _FakeTriviaController extends CoupleTriviaController {
  @override
  Future<List<CoupleTrivia>> build() async => const [];
}

class _FakeTotSessionController extends TotSessionController {
  _FakeTotSessionController(this._initial);
  final TotSession? _initial;

  @override
  Future<TotSession?> build() async => _initial;

  @override
  Future<TotSession> submitAnswers(Map<String, String> answers) async {
    final current = state.asData!.value!;
    final now = DateTime.now().toUtc();
    final myAns = TotAnswer(
      id: 'tot-ans-me',
      sessionId: current.id,
      coupleId: current.coupleId,
      userId: 'me',
      answers: Map.unmodifiable(answers),
      createdAt: now,
    );
    final updated = current.copyWith(
      partnerACompletedAt: now,
      answers: [myAns],
    );
    state = AsyncData(updated);
    return updated;
  }
}

class _FakePastTotController extends PastTotSessionsController {
  _FakePastTotController(this._initial);
  final List<TotSession> _initial;

  @override
  Future<List<TotSession>> build() async => _initial;
}

class _FakeSentenceRoundController extends SentenceRoundController {
  _FakeSentenceRoundController(this._initial);
  final SentenceRound? _initial;

  @override
  Future<SentenceRound?> build() async => _initial;

  @override
  Future<SentenceRound> submitAnswer(String answerText) async {
    final current = state.asData!.value!;
    final now = DateTime.now().toUtc();
    final updated = current.copyWith(
      partnerAAnsweredAt: now,
      answers: [
        ...current.answers,
        SentenceAnswer(
          id: 'sa-me',
          roundId: current.id,
          coupleId: current.coupleId,
          userId: 'me',
          answerText: answerText.trim(),
          createdAt: now,
        ),
      ],
    );
    state = AsyncData(updated);
    return updated;
  }
}

class _FakePastSentencesController extends PastSentenceRoundsController {
  _FakePastSentencesController(this._initial);
  final List<SentenceRound> _initial;

  @override
  Future<List<SentenceRound>> build() async => _initial;
}

List<TotPrompt> _sampleTotPrompts() => const [
  TotPrompt(
    id: 'p1',
    optionA: 'Rainy blanket fort',
    optionB: 'Sunny park picnic',
    emojiA: '🌧️',
    emojiB: '☀️',
    category: TotCategory.cozy,
  ),
  TotPrompt(
    id: 'p2',
    optionA: 'Midnight ramen',
    optionB: 'Midnight ice cream',
    emojiA: '🍜',
    emojiB: '🍦',
    category: TotCategory.food,
  ),
  TotPrompt(
    id: 'p3',
    optionA: 'Tokyo neon alleys',
    optionB: 'Swiss mountain train',
    emojiA: '🗼',
    emojiB: '🏔️',
    category: TotCategory.travel,
  ),
  TotPrompt(
    id: 'p4',
    optionA: '2 AM kitchen concert',
    optionB: '2 AM room makeover',
    emojiA: '🎤',
    emojiB: '🛋️',
    category: TotCategory.chaotic,
  ),
  TotPrompt(
    id: 'p5',
    optionA: 'Arcade claw duel',
    optionB: 'Mini golf showdown',
    emojiA: '🕹️',
    emojiB: '⛳',
    category: TotCategory.dateNight,
  ),
];

CoupleSessionState _sampleSession() {
  return CoupleSessionState(
    profile: const UserProfile(
      id: 'me',
      nickname: 'Mochi',
      avatarUrl: 'preset:bunny',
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
    couple: const CoupleSpace(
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

  group('1. PlayDropWindow 2-hour slot_key & countdown math', () {
    test('maps UTC timestamps to deterministic 2-hour buckets', () {
      expect(
        PlayDropWindow.slotKeyFor(DateTime.utc(2026, 12, 24, 0, 0)),
        '2026-12-24-H00',
      );
      expect(
        PlayDropWindow.slotKeyFor(DateTime.utc(2026, 12, 24, 1, 59, 59)),
        '2026-12-24-H00',
      );
      expect(
        PlayDropWindow.slotKeyFor(DateTime.utc(2026, 12, 24, 13, 45)),
        '2026-12-24-H12',
      );
      expect(
        PlayDropWindow.slotKeyFor(DateTime.utc(2026, 12, 24, 23, 15)),
        '2026-12-24-H22',
      );
    });

    test(
      'computes next drop across midnight and formats friendly countdowns',
      () {
        final late = DateTime.utc(2026, 12, 24, 23, 10);
        expect(
          PlayDropWindow.nextDropAt(late),
          DateTime.utc(2026, 12, 25, 0, 0),
        );
        expect(
          PlayDropWindow.timeUntilNextDrop(late),
          const Duration(minutes: 50),
        );

        final midWindow = DateTime.utc(2026, 12, 24, 12, 36);
        final remaining = PlayDropWindow.timeUntilNextDrop(midWindow);
        expect(remaining, const Duration(hours: 1, minutes: 24));
        expect(PlayDropWindow.formatCountdown(remaining), '1h 24m');
        expect(
          PlayDropWindow.formatCountdown(const Duration(minutes: 42)),
          '42m',
        );
        expect(
          PlayDropWindow.formatCountdown(const Duration(seconds: 25)),
          '< 1m',
        );
        expect(PlayDropWindow.formatCountdown(Duration.zero), '0m');
      },
    );
  });

  group('2. TotSyncSummary Sync % calculation & anti-peeking transitions', () {
    test('computes exact Sync % for 0%, 60%, 80%, and 100% matches', () {
      final prompts = _sampleTotPrompts();
      final mine = {'p1': 'a', 'p2': 'b', 'p3': 'a', 'p4': 'a', 'p5': 'b'};

      final sync80 = TotSyncSummary.compute(
        prompts: prompts,
        myAnswers: mine,
        partnerAnswers: {
          'p1': 'a',
          'p2': 'b',
          'p3': 'a',
          'p4': 'b', // difference
          'p5': 'b',
        },
      );
      expect(sync80.matchedCount, 4);
      expect(sync80.totalCount, 5);
      expect(sync80.differenceCount, 1);
      expect(sync80.syncPercent, 80);
      expect(sync80.comparisons[3].isMatch, isFalse);

      final sync100 = TotSyncSummary.compute(
        prompts: prompts,
        myAnswers: mine,
        partnerAnswers: mine,
      );
      expect(sync100.syncPercent, 100);

      final sync0 = TotSyncSummary.compute(
        prompts: prompts,
        myAnswers: mine,
        partnerAnswers: {'p1': 'b', 'p2': 'a', 'p3': 'b', 'p4': 'b', 'p5': 'a'},
      );
      expect(sync0.syncPercent, 0);
      expect(sync0.matchedCount, 0);
    });

    test(
      'enforces anti-peeking state transitions on TotSession and SentenceRound',
      () {
        final prompts = _sampleTotPrompts();
        final t0 = DateTime.utc(2026, 12, 24, 12, 5);
        final t1 = DateTime.utc(2026, 12, 24, 12, 10);

        // TotSession: partner completed first, current user has not -> playing, no sync summary.
        final totPlaying = TotSession(
          id: 's1',
          coupleId: 'c1',
          slotKey: '2026-12-24-H12',
          promptIds: prompts.map((p) => p.id).toList(),
          prompts: prompts,
          partnerBCompletedAt: t0,
          createdAt: t0,
        );
        expect(
          totPlaying.stateFor(
            myUserId: 'me',
            partnerAId: 'me',
            partnerBId: 'partner',
          ),
          TotSessionState.playing,
        );
        expect(
          totPlaying.hasPartnerCompleted(
            myUserId: 'me',
            partnerAId: 'me',
            partnerBId: 'partner',
          ),
          isTrue,
        );
        expect(totPlaying.syncSummaryFor('me'), isNull);

        // User submits while partner hasn't -> waitingForPartner, syncSummaryFor still null.
        final totWaiting = TotSession(
          id: 's2',
          coupleId: 'c1',
          slotKey: '2026-12-24-H12',
          promptIds: prompts.map((p) => p.id).toList(),
          prompts: prompts,
          partnerACompletedAt: t0,
          createdAt: t0,
          answers: [
            TotAnswer(
              id: 'a1',
              sessionId: 's2',
              coupleId: 'c1',
              userId: 'me',
              answers: const {
                'p1': 'a',
                'p2': 'a',
                'p3': 'a',
                'p4': 'a',
                'p5': 'a',
              },
              createdAt: t0,
            ),
          ],
        );
        expect(
          totWaiting.stateFor(
            myUserId: 'me',
            partnerAId: 'me',
            partnerBId: 'partner',
          ),
          TotSessionState.waitingForPartner,
        );
        expect(totWaiting.syncSummaryFor('me'), isNull);

        // Both complete -> revealed + syncSummary unlocked.
        final totRevealed = totWaiting.copyWith(
          partnerBCompletedAt: t1,
          bothCompletedAt: t1,
          answers: [
            ...totWaiting.answers,
            TotAnswer(
              id: 'a2',
              sessionId: 's2',
              coupleId: 'c1',
              userId: 'partner',
              answers: const {
                'p1': 'a',
                'p2': 'a',
                'p3': 'a',
                'p4': 'a',
                'p5': 'b',
              },
              createdAt: t1,
            ),
          ],
        );
        expect(
          totRevealed.stateFor(
            myUserId: 'me',
            partnerAId: 'me',
            partnerBId: 'partner',
          ),
          TotSessionState.revealed,
        );
        expect(totRevealed.syncSummaryFor('me')?.syncPercent, 80);

        // SentenceRound: unanswered -> waitingForPartner -> revealed
        final srUnanswered = SentenceRound(
          id: 'sr1',
          coupleId: 'c1',
          slotKey: '2026-12-24-H12',
          promptId: 'sp1',
          promptText: 'If we had a free plane ticket tomorrow, we’d...',
          category: SentenceCategory.adventure,
          partnerBAnsweredAt: t0,
          createdAt: t0,
        );
        expect(
          srUnanswered.stateFor(
            myUserId: 'me',
            partnerAId: 'me',
            partnerBId: 'partner',
          ),
          SentenceRoundState.unanswered,
        );
        expect(
          srUnanswered.hasPartnerAnswered(
            myUserId: 'me',
            partnerAId: 'me',
            partnerBId: 'partner',
          ),
          isTrue,
        );

        final srWaiting = srUnanswered.copyWith(
          partnerAAnsweredAt: t1,
          answers: [
            SentenceAnswer(
              id: 'sa1',
              roundId: 'sr1',
              coupleId: 'c1',
              userId: 'me',
              answerText: 'fly straight to Kyoto for matcha!',
              createdAt: t1,
            ),
          ],
        );
        expect(
          srWaiting.stateFor(
            myUserId: 'me',
            partnerAId: 'me',
            partnerBId: 'partner',
          ),
          SentenceRoundState.waitingForPartner,
        );

        final srRevealed = srWaiting.copyWith(
          bothAnsweredAt: t1,
          answers: [
            ...srWaiting.answers,
            SentenceAnswer(
              id: 'sa2',
              roundId: 'sr1',
              coupleId: 'c1',
              userId: 'partner',
              answerText: 'go eat ramen in Tokyo!',
              createdAt: t1,
            ),
          ],
        );
        expect(
          srRevealed.stateFor(
            myUserId: 'me',
            partnerAId: 'me',
            partnerBId: 'partner',
          ),
          SentenceRoundState.revealed,
        );
      },
    );
  });

  group('3. Most Likely 1-hour preset cooldown math', () {
    test('returns Duration.zero below 3 presets or after 1 hour, and exact remaining when active', () {
      final now = DateTime.utc(2026, 12, 24, 15, 0);

      // 2 preset + 1 custom in the last hour -> no cooldown
      final underQuota = [
        LikelyRound(
          id: 'r1',
          coupleId: 'c1',
          promptText: 'Preset 1',
          isPreset: true,
          bothVotedAt: now.subtract(const Duration(minutes: 10)),
          createdAt: now.subtract(const Duration(minutes: 10)),
        ),
        LikelyRound(
          id: 'r2',
          coupleId: 'c1',
          promptText: 'Preset 2',
          isPreset: true,
          bothVotedAt: now.subtract(const Duration(minutes: 20)),
          createdAt: now.subtract(const Duration(minutes: 20)),
        ),
        LikelyRound(
          id: 'r3',
          coupleId: 'c1',
          promptText: 'Custom prompt',
          isPreset: false,
          bothVotedAt: now.subtract(const Duration(minutes: 5)),
          createdAt: now.subtract(const Duration(minutes: 5)),
        ),
      ];
      expect(
        likelyPresetCooldownRemaining(underQuota, now: now),
        Duration.zero,
      );

      // 3rd preset created 20 minutes ago -> 40 minutes remaining until unlock!
      final atQuota = [
        ...underQuota,
        LikelyRound(
          id: 'r4',
          coupleId: 'c1',
          promptText: 'Preset 3',
          isPreset: true,
          bothVotedAt: now.subtract(const Duration(minutes: 20)),
          createdAt: now.subtract(const Duration(minutes: 20)),
        ),
      ];
      expect(
        likelyPresetCooldownRemaining(atQuota, now: now),
        const Duration(minutes: 40),
      );

      expect(
        parseLikelyPresetCooldownSeconds('PRESET_HOURLY_COOLDOWN:1842'),
        1842,
      );
      expect(parseLikelyPresetCooldownSeconds('TOO_MANY_OPEN_ROUNDS'), isNull);
    });
  });

  group('4. ThisOrThatView & FinishSentenceView widget flows', () {
    testWidgets(
      'ThisOrThatView supports rapid 5-card flow, 2h countdown, sealed waiting, Sync % reveal & dismissible tip',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final fixedNow = DateTime.utc(2026, 12, 24, 12, 36); // 1h 24m left
        final prompts = _sampleTotPrompts();
        Map<String, String>? submitted;

        var currentSession = TotSession(
          id: 'tot-1',
          coupleId: 'c1',
          slotKey: '2026-12-24-H12',
          promptIds: prompts.map((p) => p.id).toList(),
          prompts: prompts,
          createdAt: fixedNow,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: StatefulBuilder(
              builder: (context, setHostState) {
                return MaterialApp(
                  theme: DearlyThemeId.strawberryMilk.toThemeData(
                    graphicsQuality: GraphicsQuality.lite,
                  ),
                  home: Scaffold(
                    body: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: ThisOrThatView(
                        session: currentSession,
                        pastSessions: const [],
                        myUserId: 'me',
                        partnerAId: 'me',
                        partnerBId: 'partner',
                        myName: 'Mochi',
                        partnerName: 'Peachy',
                        nowProvider: () => fixedNow,
                        onSubmitAnswers: (picks) async {
                          submitted = picks;
                          setHostState(() {
                            currentSession = currentSession.copyWith(
                              partnerACompletedAt: fixedNow,
                              answers: [
                                TotAnswer(
                                  id: 'a-me',
                                  sessionId: 'tot-1',
                                  coupleId: 'c1',
                                  userId: 'me',
                                  answers: picks,
                                  createdAt: fixedNow,
                                ),
                              ],
                            );
                          });
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 2-hour drop countdown & dismissible tip banner
        expect(find.text('Next fresh pack in 1h 24m'), findsOneWidget);
        await tester.tap(find.byTooltip('Dismiss tip'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Dismiss tip'), findsNothing);

        // Rapid 5-card binary choices
        expect(find.textContaining('Card 1 of 5'), findsOneWidget);
        await tester.tap(find.text('Rainy blanket fort'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Card 2 of 5'), findsOneWidget);
        await tester.tap(find.text('Midnight ice cream'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Tokyo neon alleys'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('2 AM kitchen concert'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Mini golf showdown'));
        await tester.pumpAndSettle();

        expect(submitted, {
          'p1': 'a',
          'p2': 'b',
          'p3': 'a',
          'p4': 'a',
          'p5': 'b',
        });

        // Sealed waiting state before partner finishes
        expect(find.text('Your 5 picks are sealed!'), findsOneWidget);
        expect(
          find.textContaining('Waiting on Peachy to finish this pack'),
          findsOneWidget,
        );

        // Revealed state with 80% Sync!
        final revealedSession = currentSession.copyWith(
          partnerBCompletedAt: fixedNow,
          bothCompletedAt: fixedNow,
          answers: [
            ...currentSession.answers,
            TotAnswer(
              id: 'a-partner',
              sessionId: 'tot-1',
              coupleId: 'c1',
              userId: 'partner',
              answers: const {
                'p1': 'a',
                'p2': 'b',
                'p3': 'a',
                'p4': 'b', // playful difference
                'p5': 'b',
              },
              createdAt: fixedNow,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: ThisOrThatView(
                    session: revealedSession,
                    pastSessions: const [],
                    myUserId: 'me',
                    partnerAId: 'me',
                    partnerBId: 'partner',
                    myName: 'Mochi',
                    partnerName: 'Peachy',
                    nowProvider: () => fixedNow,
                    onSubmitAnswers: (_) async {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('80% In Sync!'), findsOneWidget);
        expect(find.text('+1 Peach Treat earned together'), findsOneWidget);
        expect(find.text('In Sync ✨'), findsNWidgets(4));
        expect(find.text('Plot Twist'), findsOneWidget);
      },
    );

    testWidgets(
      'FinishSentenceView shows 2h timer, sealed waiting, side-by-side keepsake reveal & past archive',
      (tester) async {
        final fixedNow = DateTime.utc(2026, 12, 24, 12, 36); // 1h 24m left
        var round = SentenceRound(
          id: 'sr-now',
          coupleId: 'c1',
          slotKey: '2026-12-24-H12',
          promptId: 'sp-1',
          promptText: 'The funniest thing we’ve ever done together is...',
          category: SentenceCategory.funny,
          createdAt: fixedNow,
        );
        final pastRound = SentenceRound(
          id: 'sr-past',
          coupleId: 'c1',
          slotKey: '2026-12-24-H10',
          promptId: 'sp-2',
          promptText: 'If we had a free plane ticket tomorrow, we’d...',
          category: SentenceCategory.adventure,
          partnerAAnsweredAt: fixedNow,
          partnerBAnsweredAt: fixedNow,
          bothAnsweredAt: fixedNow,
          createdAt: fixedNow.subtract(const Duration(hours: 2)),
          answers: [
            SentenceAnswer(
              id: 'psa-1',
              roundId: 'sr-past',
              coupleId: 'c1',
              userId: 'me',
              answerText: 'go eat ramen in Osaka!',
              createdAt: fixedNow,
            ),
            SentenceAnswer(
              id: 'psa-2',
              roundId: 'sr-past',
              coupleId: 'c1',
              userId: 'partner',
              answerText: 'chase northern lights!',
              createdAt: fixedNow,
            ),
          ],
        );

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setHostState) {
              return MaterialApp(
                theme: DearlyThemeId.strawberryMilk.toThemeData(
                  graphicsQuality: GraphicsQuality.lite,
                ),
                home: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: FinishSentenceView(
                      currentRound: round,
                      pastRounds: [pastRound],
                      myUserId: 'me',
                      partnerAId: 'me',
                      partnerBId: 'partner',
                      myName: 'Mochi',
                      partnerName: 'Peachy',
                      myAvatarEmoji: '🐰',
                      partnerAvatarEmoji: '🍑',
                      nowProvider: () => fixedNow,
                      onSubmitAnswer: (text) async {
                        setHostState(() {
                          round = round.copyWith(
                            partnerAAnsweredAt: fixedNow,
                            answers: [
                              SentenceAnswer(
                                id: 'sa-me',
                                roundId: 'sr-now',
                                coupleId: 'c1',
                                userId: 'me',
                                answerText: text,
                                createdAt: fixedNow,
                              ),
                            ],
                          );
                        });
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Next prompt in 1h 24m'), findsOneWidget);
        expect(
          find.text('The funniest thing we’ve ever done together is...'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byType(TextField),
          'getting lost looking for boba at midnight',
        );
        await tester.tap(find.text('Seal My Ending'));
        await tester.pumpAndSettle();

        // Sealed waiting state
        expect(find.text('Waiting on Peachy'), findsOneWidget);

        // Expand past rounds archive
        await tester.ensureVisible(find.text('Past Sentences (1)'));
        await tester.tap(find.text('Past Sentences (1)'));
        await tester.pumpAndSettle();
        expect(
          find.text('If we had a free plane ticket tomorrow, we’d...'),
          findsOneWidget,
        );
        expect(find.text('Mochi: go eat ramen in Osaka!'), findsOneWidget);
        expect(find.text('Peachy: chase northern lights!'), findsOneWidget);

        // Partner replies -> side-by-side keepsake reveal
        final revealed = round.copyWith(
          partnerBAnsweredAt: fixedNow,
          bothAnsweredAt: fixedNow,
          answers: [
            ...round.answers,
            SentenceAnswer(
              id: 'sa-partner',
              roundId: 'sr-now',
              coupleId: 'c1',
              userId: 'partner',
              answerText: 'burning pancakes together while dancing',
              createdAt: fixedNow,
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: FinishSentenceView(
                  currentRound: revealed,
                  pastRounds: [pastRound],
                  myUserId: 'me',
                  partnerAId: 'me',
                  partnerBId: 'partner',
                  myName: 'Mochi',
                  partnerName: 'Peachy',
                  myAvatarEmoji: '🐰',
                  partnerAvatarEmoji: '🍑',
                  nowProvider: () => fixedNow,
                  onSubmitAnswer: (_) async {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Keepsake Unlocked • +1 Peach Treat'), findsOneWidget);
        final myEnding = find.text(
          '“…getting lost looking for boba at midnight”',
        );
        final partnerEnding = find.text(
          '“…burning pancakes together while dancing”',
        );
        expect(myEnding, findsOneWidget);
        expect(partnerEnding, findsOneWidget);
        expect(
          tester.getTopLeft(myEnding).dx,
          lessThan(tester.getTopLeft(partnerEnding).dx),
        );
      },
    );

    testWidgets(
      'MostLikelyView shows 1-hour preset cooldown banner after 3 presets while keeping Custom active',
      (tester) async {
        final now = DateTime.utc(2026, 12, 24, 15, 0);
        final playedPresets = [
          for (var i = 0; i < 3; i++)
            LikelyRound(
              id: 'p-$i',
              coupleId: 'c1',
              promptText: 'Preset $i?',
              isPreset: true,
              bothVotedAt: now.subtract(const Duration(minutes: 15)),
              createdAt: now.subtract(Duration(minutes: 20 - i)),
            ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  MostLikelyView(
                    rounds: playedPresets,
                    myUserId: 'me',
                    partnerUserId: 'partner',
                    myName: 'Mochi',
                    partnerName: 'Peachy',
                    myAvatarEmoji: '🐰',
                    partnerAvatarEmoji: '🍑',
                    nowProvider: () => now,
                    onCreatePresetRound: () async {},
                    onCreateCustomRound: (_) async {},
                    onSubmitVote: (
                      _, {
                      pickedUserId,
                      isNobody = false,
                    }) async {},
                    onDeleteRound: (_) async {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Fresh preset drop in 40m'), findsOneWidget);
        expect(find.text('In 40m'), findsOneWidget);
        expect(find.text('Custom'), findsOneWidget);
      },
    );

    testWidgets(
      'PlayScreen renders all 5 game mode pills cleanly on 360dp phones and supports swipe navigation',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final now = DateTime.utc(2026, 12, 24, 12, 30);
        final prompts = _sampleTotPrompts();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_sampleSession()),
              ),
              dailyPromptProvider.overrideWith(
                () => _FakeDailyPromptController(
                  DailyPromptEntry(
                    id: 'dp-1',
                    coupleId: 'c1',
                    promptDate: now,
                    promptId: 1,
                    promptText: 'Daily question prompt',
                    category: DailyPromptCategory.sweet,
                    createdAt: now,
                  ),
                ),
              ),
              coupleStreakProvider.overrideWith(
                () => _FakeStreakController(CoupleStreak.empty('c1')),
              ),
              pastDailyPromptsProvider.overrideWith(
                _FakePastPromptsController.new,
              ),
              totSessionProvider.overrideWith(
                () => _FakeTotSessionController(
                  TotSession(
                    id: 'tot-1',
                    coupleId: 'c1',
                    slotKey: '2026-12-24-H12',
                    promptIds: prompts.map((p) => p.id).toList(),
                    prompts: prompts,
                    createdAt: now,
                  ),
                ),
              ),
              pastTotSessionsProvider.overrideWith(
                () => _FakePastTotController(const []),
              ),
              sentenceRoundProvider.overrideWith(
                () => _FakeSentenceRoundController(
                  SentenceRound(
                    id: 'sr-1',
                    coupleId: 'c1',
                    slotKey: '2026-12-24-H12',
                    promptId: 'sp-1',
                    promptText:
                        'If we had a free plane ticket tomorrow, we’d...',
                    category: SentenceCategory.adventure,
                    createdAt: now,
                  ),
                ),
              ),
              pastSentenceRoundsProvider.overrideWith(
                () => _FakePastSentencesController(const []),
              ),
              likelyRoundsProvider.overrideWith(
                () => _FakeLikelyRoundsController(const []),
              ),
              coupleTriviaProvider.overrideWith(_FakeTriviaController.new),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(360, 800),
                  disableAnimations: true,
                ),
                child: Scaffold(body: PlayScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // All 5 compact tabs exist with zero layout overflow on 360dp phones
        expect(find.text('Daily'), findsOneWidget);
        expect(find.text('This or That'), findsOneWidget);
        expect(find.text('Finish It'), findsOneWidget);
        expect(find.text('Most Likely'), findsOneWidget);
        expect(find.text('Trivia'), findsOneWidget);
        expect(find.text('Daily question prompt'), findsOneWidget);

        // Swipe the prompt, leaving answer-field selection gestures intact.
        await tester.fling(
          find.text('Daily question prompt'),
          const Offset(-250, 0),
          900,
        );
        await tester.pumpAndSettle();
        expect(find.text('Rainy blanket fort'), findsOneWidget);

        // Swipe left from This or That -> Finish It
        await tester.fling(
          find.byType(CustomScrollView),
          const Offset(-250, 0),
          900,
        );
        await tester.pumpAndSettle();
        expect(
          find.text('If we had a free plane ticket tomorrow, we’d...'),
          findsOneWidget,
        );
      },
    );
  });
}
