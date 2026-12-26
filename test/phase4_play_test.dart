import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/play/domain/play_models.dart';
import 'package:dearly/features/play/play_screen.dart';
import 'package:dearly/features/play/presentation/play_providers.dart';
import 'package:dearly/features/play/presentation/widgets/play_controls.dart';
import 'package:flutter/services.dart';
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

class _FakeDailyPromptController extends DailyPromptController {
  _FakeDailyPromptController(this._initial);
  final DailyPromptEntry? _initial;

  @override
  Future<DailyPromptEntry?> build() async => _initial;

  @override
  Future<DailyPromptEntry> submitAnswer(String answerText) async {
    final current = state.asData!.value!;
    final now = DateTime.now().toUtc();
    final myAnswer = DailyAnswer(
      id: 'ans-me',
      couplePromptId: current.id,
      coupleId: current.coupleId,
      userId: 'me',
      answerText: answerText.trim(),
      createdAt: now,
    );

    final updated = current.copyWith(
      partnerAAnsweredAt: now,
      bothAnsweredAt: current.partnerBAnsweredAt == null ? null : now,
      answers: [myAnswer, ...current.answers],
    );
    state = AsyncData(updated);
    if (updated.isRevealed) _recordCompletion(updated.promptDate);
    return updated;
  }

  void revealPartnerAnswer(String partnerText) {
    final current = state.asData!.value!;
    final now = DateTime.now().toUtc();
    final updated = current.copyWith(
      partnerBAnsweredAt: now,
      bothAnsweredAt: now,
      answers: [
        ...current.answers,
        DailyAnswer(
          id: 'ans-partner',
          couplePromptId: current.id,
          coupleId: current.coupleId,
          userId: 'partner',
          answerText: partnerText,
          createdAt: now,
        ),
      ],
    );
    state = AsyncData(updated);
    _recordCompletion(current.promptDate);
  }

  void _recordCompletion(DateTime promptDate) {
    final streakCtrl = ref.read(coupleStreakProvider.notifier);
    if (streakCtrl is _FakeStreakController) {
      streakCtrl.recordCompletion(promptDate);
    }
  }
}

class _FakeStreakController extends CoupleStreakController {
  _FakeStreakController(this._initial);
  final CoupleStreak _initial;

  @override
  Future<CoupleStreak> build() async => _initial;

  void recordCompletion(DateTime promptDate) {
    final current = state.asData?.value ?? _initial;
    state = AsyncData(
      StreakCalculator.applyCompletion(
        current: current,
        promptDate: promptDate,
      ),
    );
  }
}

class _FakePastPromptsController extends PastDailyPromptsController {
  _FakePastPromptsController(this._initial);
  final List<DailyPromptEntry> _initial;

  @override
  Future<List<DailyPromptEntry>> build() async => _initial;
}

class _FakeLikelyRoundsController extends LikelyRoundsController {
  _FakeLikelyRoundsController(
    this._initial, {
    this.autoPartnerPickForRound = const {},
  });

  final List<LikelyRound> _initial;
  final Map<String, String> autoPartnerPickForRound;
  int _counter = 0;

  @override
  Future<List<LikelyRound>> build() async => _initial;

  @override
  Future<LikelyRound> createRound({String? customPrompt}) async {
    final clean = customPrompt?.trim();
    final isPreset = clean == null || clean.isEmpty;
    final created = LikelyRound(
      id: 'round-new-${++_counter}',
      coupleId: 'c1',
      promptText: isPreset
          ? 'Who’s more likely to suggest midnight dessert out of nowhere?'
          : clean,
      isPreset: isPreset,
      createdBy: 'me',
      createdAt: DateTime.now().toUtc(),
    );
    final current = state.asData?.value ?? const <LikelyRound>[];
    state = AsyncData([created, ...current]);
    return created;
  }

  @override
  Future<LikelyRound> submitVote({
    required String roundId,
    String? pickedUserId,
    bool isNobody = false,
  }) async {
    final current = state.asData?.value ?? const <LikelyRound>[];
    final target = current.firstWhere((r) => r.id == roundId);
    final now = DateTime.now().toUtc();
    final myVote = LikelyVote(
      id: 'v-me-$roundId',
      roundId: roundId,
      coupleId: target.coupleId,
      voterId: 'me',
      pickedUserId: isNobody ? null : pickedUserId,
      isNobody: isNobody,
      votedAt: now,
    );

    final partnerPick = autoPartnerPickForRound[roundId];
    final votes = <LikelyVote>[
      myVote,
      if (partnerPick != null)
        LikelyVote(
          id: 'v-partner-$roundId',
          roundId: roundId,
          coupleId: target.coupleId,
          voterId: 'partner',
          pickedUserId: partnerPick,
          votedAt: now,
        ),
    ];

    final updated = target.copyWith(
      bothVotedAt: partnerPick != null ? now : null,
      votes: votes,
    );
    state = AsyncData([
      for (final r in current)
        if (r.id == roundId) updated else r,
    ]);
    return updated;
  }

  @override
  Future<void> deleteRound(String roundId) async {
    final current = state.asData?.value ?? const <LikelyRound>[];
    state = AsyncData(current.where((r) => r.id != roundId).toList());
  }
}

class _FakeTriviaController extends CoupleTriviaController {
  _FakeTriviaController(this._initial);
  final List<CoupleTrivia> _initial;
  int _counter = 0;

  @override
  Future<List<CoupleTrivia>> build() async => _initial;

  @override
  Future<CoupleTrivia> createQuestion({
    required String questionText,
    required List<String> options,
    required int correctIndex,
  }) async {
    final created = CoupleTrivia(
      id: 'trivia-new-${++_counter}',
      coupleId: 'c1',
      authorId: 'me',
      questionText: questionText.trim(),
      options: List.unmodifiable(options.map((o) => o.trim())),
      correctIndex: correctIndex,
      createdAt: DateTime.now().toUtc(),
    );
    final current = state.asData?.value ?? const <CoupleTrivia>[];
    state = AsyncData([created, ...current]);
    return created;
  }

  @override
  Future<CoupleTrivia> submitGuess({
    required String triviaId,
    required int guessedIndex,
  }) async {
    final current = state.asData?.value ?? const <CoupleTrivia>[];
    final target = current.firstWhere((t) => t.id == triviaId);
    final updated = target.copyWith(
      guessedBy: 'me',
      guessedIndex: guessedIndex,
      isCorrect: guessedIndex == target.correctIndex,
      answeredAt: DateTime.now().toUtc(),
    );
    state = AsyncData([
      for (final item in current)
        if (item.id == triviaId) updated else item,
    ]);
    return updated;
  }

  @override
  Future<void> deleteQuestion(String triviaId) async {
    final current = state.asData?.value ?? const <CoupleTrivia>[];
    state = AsyncData(current.where((t) => t.id != triviaId).toList());
  }
}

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

  group('StreakCalculator increment & reset math', () {
    test(
      'starts at 1, increments on consecutive days, and updates longest',
      () {
        var streak = CoupleStreak.empty('c1');

        streak = StreakCalculator.applyCompletion(
          current: streak,
          promptDate: DateTime(2026, 12, 20),
        );
        expect(streak.currentStreak, 1);
        expect(streak.longestStreak, 1);
        expect(streak.lastCompletedDate, DateTime(2026, 12, 20));

        // Same-day completion is idempotent.
        streak = StreakCalculator.applyCompletion(
          current: streak,
          promptDate: DateTime(2026, 12, 20),
        );
        expect(streak.currentStreak, 1);
        expect(streak.longestStreak, 1);

        // Next consecutive day increments to 2 and 3.
        streak = StreakCalculator.applyCompletion(
          current: streak,
          promptDate: DateTime(2026, 12, 21),
        );
        expect(streak.currentStreak, 2);
        expect(streak.longestStreak, 2);

        streak = StreakCalculator.applyCompletion(
          current: streak,
          promptDate: DateTime(2026, 12, 22),
        );
        expect(streak.currentStreak, 3);
        expect(streak.longestStreak, 3);
      },
    );

    test('resets current streak to 1 after a gap while preserving longest', () {
      final streak = CoupleStreak(
        coupleId: 'c1',
        currentStreak: 5,
        longestStreak: 5,
        lastCompletedDate: DateTime(2026, 12, 18),
        updatedAt: DateTime.utc(2026, 12, 18),
      );

      // Skipped Dec 19 -> completed Dec 20 -> resets to 1, longest stays 5.
      final afterGap = StreakCalculator.applyCompletion(
        current: streak,
        promptDate: DateTime(2026, 12, 20),
      );
      expect(afterGap.currentStreak, 1);
      expect(afterGap.longestStreak, 5);
      expect(afterGap.lastCompletedDate, DateTime(2026, 12, 20));
    });

    test('does not regress streak when completing an older catch-up day', () {
      final streak = CoupleStreak(
        coupleId: 'c1',
        currentStreak: 4,
        longestStreak: 6,
        lastCompletedDate: DateTime(2026, 12, 23),
        updatedAt: DateTime.utc(2026, 12, 23),
      );

      final unchanged = StreakCalculator.applyCompletion(
        current: streak,
        promptDate: DateTime(2026, 12, 20),
      );
      expect(unchanged.currentStreak, 4);
      expect(unchanged.longestStreak, 6);
      expect(unchanged.lastCompletedDate, DateTime(2026, 12, 23));
    });

    test('effectiveCurrentStreak stays live today & yesterday, expires after 2+ days', () {
      final streak = CoupleStreak(
        coupleId: 'c1',
        currentStreak: 7,
        longestStreak: 7,
        lastCompletedDate: DateTime(2026, 12, 22),
        updatedAt: DateTime.utc(2026, 12, 22),
      );

      expect(
        StreakCalculator.effectiveCurrentStreak(
          streak: streak,
          today: DateTime(2026, 12, 22),
        ),
        7,
      );
      expect(
        StreakCalculator.effectiveCurrentStreak(
          streak: streak,
          today: DateTime(2026, 12, 23),
        ),
        7,
      );
      expect(
        StreakCalculator.effectiveCurrentStreak(
          streak: streak,
          today: DateTime(2026, 12, 24),
        ),
        0,
      );
    });
  });

  group('DailyPromptEntry 3-state transitions', () {
    test('transitions cleanly from unanswered -> waitingForPartner -> revealed', () {
      final t0 = DateTime.utc(2026, 12, 23, 9);
      final t1 = DateTime.utc(2026, 12, 23, 10);
      final t2 = DateTime.utc(2026, 12, 23, 11);

      // State 1: Neither answered (or partner answered first, user hasn't yet).
      final initial = DailyPromptEntry.fromJson({
        'id': 'dp-1',
        'couple_id': 'c1',
        'prompt_date': '2026-12-23',
        'prompt_id': 1,
        'partner_a_answered_at': null,
        'partner_b_answered_at': t0.toIso8601String(),
        'both_answered_at': null,
        'created_at': t0.toIso8601String(),
        'daily_prompt_bank': {
          'prompt_text': 'What tiny thing I did recently made you smile?',
          'category': 'sweet',
          'couple_type_filter': 'all',
        },
        'daily_question_answers': const [],
      });

      expect(
        initial.stateFor(
          myUserId: 'me',
          partnerAId: 'me',
          partnerBId: 'partner',
        ),
        DailyPromptState.unanswered,
      );
      expect(
        initial.hasPartnerAnswered(
          myUserId: 'me',
          partnerAId: 'me',
          partnerBId: 'partner',
        ),
        isTrue,
      );

      // State 2: User answered, waiting on partner (no both_answered_at yet).
      final waiting = DailyPromptEntry(
        id: 'dp-2',
        coupleId: 'c1',
        promptDate: DateTime(2026, 12, 23),
        promptId: 1,
        promptText: 'What tiny thing I did recently made you smile?',
        category: DailyPromptCategory.sweet,
        partnerAAnsweredAt: t1,
        createdAt: t0,
        answers: [
          DailyAnswer(
            id: 'a1',
            couplePromptId: 'dp-2',
            coupleId: 'c1',
            userId: 'me',
            answerText: 'Your surprise iced coffee!',
            createdAt: t1,
          ),
        ],
      );

      expect(
        waiting.stateFor(
          myUserId: 'me',
          partnerAId: 'me',
          partnerBId: 'partner',
        ),
        DailyPromptState.waitingForPartner,
      );
      expect(waiting.answerFor('me')?.answerText, 'Your surprise iced coffee!');
      expect(waiting.partnerAnswerFor('me'), isNull);

      // State 3: Both answered -> revealed!
      final revealed = waiting.copyWith(
        partnerBAnsweredAt: t2,
        bothAnsweredAt: t2,
        answers: [
          ...waiting.answers,
          DailyAnswer(
            id: 'a2',
            couplePromptId: 'dp-2',
            coupleId: 'c1',
            userId: 'partner',
            answerText: 'Your handwritten sticky note!',
            createdAt: t2,
          ),
        ],
      );

      expect(
        revealed.stateFor(
          myUserId: 'me',
          partnerAId: 'me',
          partnerBId: 'partner',
        ),
        DailyPromptState.revealed,
      );
      expect(
        revealed.partnerAnswerFor('me')?.answerText,
        'Your handwritten sticky note!',
      );
    });
  });

  group('LikelyRound agreement calculation & summary', () {
    test(
      'calculates unvoted, waiting, agreed, and split states accurately',
      () {
        final now = DateTime.utc(2026, 12, 23, 12);

        final unvoted = LikelyRound(
          id: 'r0',
          coupleId: 'c1',
          promptText: 'Who’s more likely to steal the blankets?',
          createdAt: now,
        );
        expect(unvoted.stateFor('me'), LikelyRoundState.unvoted);
        expect(unvoted.agreed, isNull);

        final waiting = unvoted.copyWith(
          votes: [
            LikelyVote(
              id: 'v1',
              roundId: 'r0',
              coupleId: 'c1',
              voterId: 'me',
              pickedUserId: 'partner',
              votedAt: now,
            ),
          ],
        );
        expect(waiting.stateFor('me'), LikelyRoundState.waitingForPartner);
        expect(waiting.agreed, isNull);

        final agreedRound = waiting.copyWith(
          bothVotedAt: now,
          votes: [
            ...waiting.votes,
            LikelyVote(
              id: 'v2',
              roundId: 'r0',
              coupleId: 'c1',
              voterId: 'partner',
              pickedUserId: 'partner',
              votedAt: now,
            ),
          ],
        );
        expect(agreedRound.stateFor('me'), LikelyRoundState.revealed);
        expect(agreedRound.agreed, isTrue);
        expect(agreedRound.agreedPickedUserId, 'partner');

        final splitRound = LikelyRound(
          id: 'r1',
          coupleId: 'c1',
          promptText: 'Who’s more likely to burn toast?',
          bothVotedAt: now,
          createdAt: now,
          votes: [
            LikelyVote(
              id: 'v3',
              roundId: 'r1',
              coupleId: 'c1',
              voterId: 'me',
              pickedUserId: 'partner',
              votedAt: now,
            ),
            LikelyVote(
              id: 'v4',
              roundId: 'r1',
              coupleId: 'c1',
              voterId: 'partner',
              pickedUserId: 'me',
              votedAt: now,
            ),
          ],
        );
        expect(splitRound.agreed, isFalse);
        expect(splitRound.agreedPickedUserId, isNull);

        final summary = LikelyAgreementSummary.fromRounds([
          unvoted,
          waiting,
          agreedRound,
          splitRound,
        ]);
        expect(summary.revealedCount, 2);
        expect(summary.agreedCount, 1);
        expect(summary.agreementPercent, 50);
      },
    );
  });

  group('CoupleTrivia & TriviaScoreSummary scoring', () {
    test(
      'computes per-partner scores, overall accuracy, and pending counts',
      () {
        final now = DateTime.utc(2026, 12, 23, 14);
        final items = [
          // Partner asked, I guessed right.
          CoupleTrivia.fromJson({
            'id': 't1',
            'couple_id': 'c1',
            'author_id': 'partner',
            'question_text': 'Favorite ice cream?',
            'options': ['Matcha', 'Strawberry', 'Vanilla'],
            'correct_index': 1,
            'guessed_by': 'me',
            'guessed_index': 1,
            'is_correct': true,
            'answered_at': now.toIso8601String(),
            'created_at': now.toIso8601String(),
          }),
          // Partner asked, I guessed wrong.
          CoupleTrivia(
            id: 't2',
            coupleId: 'c1',
            authorId: 'partner',
            questionText: 'Dream pet?',
            options: const ['Corgi', 'Scottish Fold', 'Bunny'],
            correctIndex: 0,
            guessedBy: 'me',
            guessedIndex: 2,
            isCorrect: false,
            answeredAt: now,
            createdAt: now,
          ),
          // I asked, partner guessed right.
          CoupleTrivia(
            id: 't3',
            coupleId: 'c1',
            authorId: 'me',
            questionText: 'Go-to boba topping?',
            options: const ['Boba', 'Pudding', 'Cheese foam'],
            correctIndex: 0,
            guessedBy: 'partner',
            guessedIndex: 0,
            isCorrect: true,
            answeredAt: now,
            createdAt: now,
          ),
          // Pending for me to answer.
          CoupleTrivia(
            id: 't4',
            coupleId: 'c1',
            authorId: 'partner',
            questionText: 'Favorite season?',
            options: const ['Spring', 'Autumn', 'Winter'],
            correctIndex: 1,
            createdAt: now,
          ),
          // Pending for partner to answer.
          CoupleTrivia(
            id: 't5',
            coupleId: 'c1',
            authorId: 'me',
            questionText: 'Coffee order?',
            options: const ['Oat Latte', 'Americano', 'Matcha'],
            correctIndex: 0,
            createdAt: now,
          ),
        ];

        expect(items[3].canAnswer('me'), isTrue);
        expect(items[3].canAnswer('partner'), isFalse);
        expect(items[4].canAnswer('me'), isFalse);
        expect(items[4].isAuthoredBy('me'), isTrue);

        final summary = TriviaScoreSummary.compute(items, myUserId: 'me');
        expect(summary.totalAnswered, 3);
        expect(summary.totalCorrect, 2);
        expect(summary.accuracyPercent, 67);
        expect(summary.myAnswered, 2);
        expect(summary.myCorrect, 1);
        expect(summary.partnerAnswered, 1);
        expect(summary.partnerCorrect, 1);
        expect(summary.pendingForMe, 1);
        expect(summary.pendingForPartner, 1);
      },
    );
  });

  group('PlayScreen widget interactions', () {
    for (final theme in DearlyThemeId.values) {
      testWidgets(
        '${theme.id} • private reveal, split picks, feedback and contrast',
        (tester) async {
          // Keep the streak visible while measuring its scale during the reveal.
          final reduced = theme.index.isOdd;
          final size = Size(340, reduced ? 800 : 1200);
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final haptics = <String>[];
          final messenger = tester.binding.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(SystemChannels.platform, (
            call,
          ) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add(call.arguments as String);
            }
            return null;
          });
          addTearDown(
            () => messenger.setMockMethodCallHandler(
              SystemChannels.platform,
              null,
            ),
          );
          final today = DateTime.now();
          final category = DailyPromptCategory
              .values[theme.index % DailyPromptCategory.values.length];
          final daily = _FakeDailyPromptController(
            DailyPromptEntry(
              id: 'today',
              coupleId: 'c1',
              promptDate: today,
              promptId: 1,
              promptText: 'Our favorite song?',
              category: category,
              createdAt: today,
              partnerBAnsweredAt: today,
              // Even an early row must never appear before both answers unlock.
              answers: [
                DailyAnswer(
                  id: 'other',
                  couplePromptId: 'today',
                  coupleId: 'c1',
                  userId: 'partner',
                  answerText: 'Secret song',
                  createdAt: today,
                ),
              ],
            ),
          );
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                coupleSessionProvider.overrideWith(
                  () => _FakeSessionController(_sampleSession()),
                ),
                dailyPromptProvider.overrideWith(() => daily),
                coupleStreakProvider.overrideWith(
                  () => _FakeStreakController(CoupleStreak.empty('c1')),
                ),
                pastDailyPromptsProvider.overrideWith(
                  () => _FakePastPromptsController([]),
                ),
                likelyRoundsProvider.overrideWith(
                  () => _FakeLikelyRoundsController(
                    [
                      LikelyRound(
                        id: 'r',
                        coupleId: 'c1',
                        promptText: 'Who sings first?',
                        createdAt: today,
                      ),
                    ],
                    autoPartnerPickForRound: const {'r': 'partner'},
                  ),
                ),
                coupleTriviaProvider.overrideWith(
                  () => _FakeTriviaController([
                    for (final id in ['first', 'second'])
                      CoupleTrivia(
                        id: id,
                        coupleId: 'c1',
                        authorId: 'partner',
                        questionText: 'Best dessert $id?',
                        options: const ['Cake', 'Pie', 'Mochi'],
                        correctIndex: 1,
                        createdAt: today,
                      ),
                  ]),
                ),
              ],
              child: MaterialApp(
                theme: theme.toThemeData(),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    disableAnimations: reduced,
                    textScaler: TextScaler.linear(1.15),
                  ),
                  child: const Scaffold(body: PlayScreen()),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          Future<void> tapVisible(Finder target) async {
            await Scrollable.ensureVisible(
              tester.element(target),
              alignment: .9,
            );
            await tester.pumpAndSettle();
            await tester.tap(target);
          }

          Finder withinPlay(Type type) => find.descendant(
            of: find.byType(PlayScreen),
            matching: find.byType(type),
          );
          void checkPills() {
            final p = theme.palette;
            for (final pill in tester.widgetList<PlayPill>(
              find.byType(PlayPill),
            )) {
              final fg = p.textPrimary.computeLuminance() + .05;
              final bg = (pill.fill ?? p.surfaceSoft).computeLuminance() + .05;
              expect(
                fg > bg ? fg / bg : bg / fg,
                greaterThanOrEqualTo(4.5),
                reason: pill.label,
              );
            }
            expect(withinPlay(BackdropFilter), findsNothing);
            expect(withinPlay(CircularProgressIndicator), findsNothing);
            if (reduced) expect(withinPlay(AnimatedSwitcher), findsNothing);
          }

          expect(find.text(category.label), findsOneWidget);
          expect(find.text('Peachy sealed an answer'), findsOneWidget);
          expect(find.text('Secret song'), findsNothing);
          checkPills();
          await tester.enterText(find.byType(TextField), 'Our song');
          await tapVisible(find.text('Seal & Submit'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 90));
          expect(find.text('Secret song'), findsOneWidget);
          expect(
            find.text('Peachy sealed an answer'),
            reduced ? findsNothing : findsOneWidget,
          );
          if (!reduced) {
            expect(find.text('1 day streak'), findsOneWidget);
            // Balanced reveals the new streak without an Ultra bounce.
            expect(
              find.ancestor(
                of: find.text('1 day streak'),
                matching: find.byType(ScaleTransition),
              ),
              findsNothing,
            );
            expect(
              find.ancestor(
                of: find.text('Secret song'),
                matching: find.byType(FadeTransition),
              ),
              findsWidgets,
            );
          }
          await tester.pumpAndSettle();
          expect(find.text('Peachy sealed an answer'), findsNothing);
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, 450),
          );
          await tester.pumpAndSettle();
          expect(find.text('Best 1'), findsOneWidget);
          expect(
            haptics.where((e) => e == 'HapticFeedbackType.lightImpact'),
            hasLength(1),
          );
          await tapVisible(find.text('Most Likely'));
          await tester.pumpAndSettle();
          haptics.clear();
          await Scrollable.ensureVisible(
            tester.element(find.text('Me')),
            alignment: .75,
          );
          await tester.pumpAndSettle();
          final press = await tester.startGesture(
            tester.getCenter(find.text('Me')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          if (!reduced) {
            final scale = find.ancestor(
              of: find.text('Me'),
              matching: find.byType(ScaleTransition),
            );
            expect(
              tester.widget<ScaleTransition>(scale.first).scale.value,
              lessThan(1),
            );
          }
          await press.up();
          await tester.pumpAndSettle();
          expect(haptics, ['HapticFeedbackType.selectionClick']);
          expect(find.text('Plot twist!'), findsOneWidget);
          expect(
            tester.getTopLeft(find.text('You picked')).dx,
            lessThan(tester.getTopLeft(find.text('Peachy picked')).dx),
          );
          checkPills();
          await tapVisible(find.text('Trivia'));
          await tester.pumpAndSettle();
          haptics.clear();
          await tapVisible(find.text('Cake').first);
          await tester.pumpAndSettle();
          expect(find.text('Nice try!'), findsOneWidget);
          expect(find.text('0/1'), findsOneWidget);
          final coral = tester
              .widget<PlayPill>(find.widgetWithText(PlayPill, 'Nice try!'))
              .fill;
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -350),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getTopLeft(find.text('Best dessert first?')).dy,
            lessThan(tester.getTopLeft(find.text('Best dessert second?')).dy),
          );
          await tapVisible(find.text('Pie').last);
          await tester.pumpAndSettle();
          expect(find.text('✨ Nailed it!'), findsOneWidget);
          final mint = tester
              .widget<PlayPill>(find.widgetWithText(PlayPill, '✨ Nailed it!'))
              .fill;
          expect(mint, isNotNull);
          expect(coral, isNotNull);
          expect(mint, isNot(coral));
          expect(haptics, [
            'HapticFeedbackType.lightImpact',
            'HapticFeedbackType.lightImpact',
          ]);
          checkPills();
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, 1000),
          );
          await tester.pumpAndSettle();
          expect(find.text('1/2'), findsOneWidget);
          await tapVisible(find.text('Daily'));
          await tester.pumpAndSettle();
          expect(find.text('Secret song'), findsOneWidget);
          expect(haptics, isNot(contains('HapticFeedbackType.mediumImpact')));
          expect(tester.binding.transientCallbackCount, 0);
        },
      );
    }

    testWidgets(
      'Daily 3-state reveal, Past Answers archive, Most Likely voting, and Trivia scoring',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final today = StreakCalculator.dateOnly(DateTime.now());
        final yesterday = today.subtract(const Duration(days: 1));
        final nowUtc = DateTime.now().toUtc();

        final dailyCtrl = _FakeDailyPromptController(
          DailyPromptEntry(
            id: 'dp-today',
            coupleId: 'c1',
            promptDate: today,
            promptId: 1,
            promptText:
                'What tiny thing I did recently made you secretly smile?',
            category: DailyPromptCategory.sweet,
            createdAt: nowUtc,
          ),
        );

        final pastEntries = [
          DailyPromptEntry(
            id: 'dp-prev',
            coupleId: 'c1',
            promptDate: yesterday,
            promptId: 2,
            promptText: 'What song plays during our love story montage?',
            category: DailyPromptCategory.playful,
            partnerAAnsweredAt: nowUtc,
            partnerBAnsweredAt: nowUtc,
            bothAnsweredAt: nowUtc,
            createdAt: nowUtc,
            answers: [
              DailyAnswer(
                id: 'pa-1',
                couplePromptId: 'dp-prev',
                coupleId: 'c1',
                userId: 'me',
                answerText: 'Lover by Taylor Swift',
                createdAt: nowUtc,
              ),
              DailyAnswer(
                id: 'pa-2',
                couplePromptId: 'dp-prev',
                coupleId: 'c1',
                userId: 'partner',
                answerText: 'Glue Song by beabadoobee',
                createdAt: nowUtc,
              ),
            ],
          ),
        ];

        final initialStreak = CoupleStreak(
          coupleId: 'c1',
          currentStreak: 3,
          longestStreak: 5,
          lastCompletedDate: yesterday,
          updatedAt: nowUtc,
        );

        final initialRounds = [
          LikelyRound(
            id: 'r-agree',
            coupleId: 'c1',
            promptText: 'Who’s more likely to fall asleep during movie night?',
            createdAt: nowUtc,
          ),
        ];

        final initialTrivia = [
          CoupleTrivia(
            id: 'tr-1',
            coupleId: 'c1',
            authorId: 'partner',
            questionText: 'What is Peachy’s favorite midnight snack?',
            options: const ['Ramen', 'Strawberry Mochi', 'Tacos'],
            correctIndex: 1,
            createdAt: nowUtc,
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_sampleSession()),
              ),
              dailyPromptProvider.overrideWith(() => dailyCtrl),
              coupleStreakProvider.overrideWith(
                () => _FakeStreakController(initialStreak),
              ),
              pastDailyPromptsProvider.overrideWith(
                () => _FakePastPromptsController(pastEntries),
              ),
              likelyRoundsProvider.overrideWith(
                () => _FakeLikelyRoundsController(
                  initialRounds,
                  autoPartnerPickForRound: const {'r-agree': 'partner'},
                ),
              ),
              coupleTriviaProvider.overrideWith(
                () => _FakeTriviaController(initialTrivia),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const MediaQuery(
                data: MediaQueryData(
                  disableAnimations: true,
                  size: Size(390, 844),
                ),
                child: Scaffold(body: PlayScreen()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Header shows Streak Flame pill and no BackdropFilter anywhere.
        expect(find.text('3 day streak'), findsOneWidget);
        expect(find.text('Best 5'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);

        // 1) Daily state: Unanswered -> enter answer -> submit -> Waiting sealed card.
        expect(
          find.text('What tiny thing I did recently made you secretly smile?'),
          findsOneWidget,
        );
        await tester.enterText(
          find.byType(TextField),
          'You made me warm tea before work!',
        );
        await tester.tap(find.text('Seal & Submit'));
        await tester.pumpAndSettle();

        expect(find.text('Waiting on Peachy'), findsOneWidget);
        expect(find.text('You made me warm tea before work!'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);

        // Partner answers -> Revealed state + streak increments to 4!
        dailyCtrl.revealPartnerAnswer('You saved me the last strawberry!');
        await tester.pumpAndSettle();

        expect(find.text('4 day streak'), findsOneWidget);
        expect(find.text('You saved me the last strawberry!'), findsOneWidget);

        // Expand Past Answers archive.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Past Answers (1)'));
        await tester.pumpAndSettle();
        expect(
          find.text('What song plays during our love story montage?'),
          findsOneWidget,
        );

        // 2) Switch to Most Likely tab.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Most Likely'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Most Likely'));
        await tester.pumpAndSettle();

        expect(
          find.text('Who’s more likely to fall asleep during movie night?'),
          findsOneWidget,
        );
        await tester.tap(find.text('Peachy').last);
        await tester.pumpAndSettle();
        expect(find.text('Twins! You agreed!'), findsOneWidget);

        // Start a brand-new random preset round.
        await tester.tap(find.text('New Round'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Who’s more likely to suggest midnight dessert out of nowhere?',
          ),
          findsOneWidget,
        );

        // 3) Switch to Trivia tab.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Trivia'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Trivia'));
        await tester.pumpAndSettle();

        expect(
          find.text('What is Peachy’s favorite midnight snack?'),
          findsOneWidget,
        );
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -250));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Strawberry Mochi'));
        await tester.pumpAndSettle();

        expect(find.text('✨ Nailed it!'), findsOneWidget);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
        await tester.pumpAndSettle();
        expect(find.text('1/1'), findsOneWidget);

        // Create a new 3-option trivia question.
        await tester.tap(find.text('Ask Trivia'));
        await tester.pumpAndSettle();

        expect(find.text('Quiz My Partner'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Question'),
          'My comfort movie?',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Option A (Correct Answer)'),
          'Spirited Away',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Option B'),
          'Ponyo',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Option C'),
          'Totoro',
        );
        await tester.tap(find.text('B').last);
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(TextFormField, 'Option B (Correct Answer)'),
          findsOneWidget,
        );
        await tester.ensureVisible(find.text('Send Trivia'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Send Trivia'));
        await tester.pumpAndSettle();

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -540));
        await tester.pumpAndSettle();
        expect(find.text('My comfort movie?'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);
      },
    );
  });
}
