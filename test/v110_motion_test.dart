import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/cozy_motion.dart';
import 'package:dearly/core/widgets/pastel_selector.dart';
import 'package:dearly/features/decide/decide_screen.dart';
import 'package:dearly/features/goals/goals_screen.dart';
import 'package:dearly/features/play/domain/play_models.dart';
import 'package:dearly/features/play/play_screen.dart';
import 'package:dearly/features/play/presentation/widgets/most_likely_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final now = DateTime.utc(2026);
  for (final (screen, sections) in [
    (const DecideScreen(), ['Matches', 'Swipe']),
    (
      const PlayScreen(),
      ['This or That', 'Finish It', 'Most Likely', 'Trivia', 'Daily'],
    ),
    (
      CustomScrollView(
        slivers: [
          MostLikelyView(
            rounds: [
              LikelyRound(
                id: 'open',
                coupleId: 'c',
                promptText: 'Adopt a puppy?',
                createdAt: now,
              ),
              LikelyRound(
                id: 'answered',
                coupleId: 'c',
                promptText: 'Plan a trip?',
                createdAt: now,
                bothVotedAt: now,
                votes: [
                  for (final id in ['a', 'b'])
                    LikelyVote(
                      id: id,
                      roundId: 'answered',
                      coupleId: 'c',
                      voterId: id,
                      pickedUserId: 'a',
                      votedAt: now,
                    ),
                ],
              ),
            ],
            myUserId: 'a',
            partnerUserId: 'b',
            myName: 'A',
            partnerName: 'B',
            myAvatarEmoji: '🍑',
            partnerAvatarEmoji: '🍓',
            onCreatePresetRound: () async {},
            onCreateCustomRound: (_) async {},
            onSubmitVote: (_, {pickedUserId, isNobody = false}) async {},
            onDeleteRound: (_) async {},
          ),
        ],
      ),
      ['Answered (1)', 'Unanswered (1)'],
    ),
    (const GoalsScreen(), ['Date Fund', 'Capsules', 'Bucket List']),
  ]) {
    testWidgets('${screen.runtimeType} replays entrances on every return', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.balanced,
            ),
            home: Scaffold(body: screen),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final name in [...sections, ...sections]) {
        final tab = find
            .descendant(
              of: find.byType(PastelSelector),
              matching: find.text(name),
            )
            .first;
        await tester.ensureVisible(tab);
        await tester.pumpAndSettle();
        await tester.tap(tab);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final transitions = find.descendant(
          of: find.byType(CozyEntrance),
          matching: find.byType(FadeTransition),
        );
        bool moving() => tester
            .widgetList<FadeTransition>(transitions)
            .any((fade) => fade.opacity.value < 1);
        expect(moving(), isTrue, reason: name);
        await tester.pumpAndSettle();
        expect(moving(), isFalse, reason: name);
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final tier in GraphicsQuality.values) {
    testWidgets(
      'Progress, count and single success burst respect ${tier.label} and reduced motion',
      (tester) async {
        Future<void> render(
          int token, {
          bool done = false,
          bool reduced = false,
        }) => tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.matchaCream.toThemeData(graphicsQuality: tier),
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Scaffold(
                body: CozyReplayScope(
                  token: token,
                  child: Column(
                    children: [
                      CozyCount(value: 9, format: (n) => '$n days'),
                      const CozyProgressBar(
                        value: .75,
                        color: Colors.pink,
                        backgroundColor: Colors.white,
                      ),
                      CozyCelebration(
                        complete: done,
                        child: const SizedBox.square(dimension: 48),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final sparks = find.descendant(
          of: find.byType(CozyCelebration),
          matching: find.byType(SlideTransition),
        );
        final fills = find.descendant(
          of: find.byType(CozyProgressBar),
          matching: find.byType(Transform),
        );
        double scale() => tester.widget<Transform>(fills).transform.entry(0, 0);
        final numbers = find.descendant(
          of: find.byType(CozyCount),
          matching: find.byType(FractionalTranslation),
        );
        await render(0);
        await tester.pumpAndSettle();
        expect(scale(), .75);
        await render(1, done: true);
        await tester.pump(const Duration(milliseconds: 60));
        if (tier == GraphicsQuality.lite) {
          expect(sparks, findsNothing);
          expect(numbers, findsNothing);
          expect(scale(), .75);
        } else {
          expect(sparks, findsNWidgets(tier == GraphicsQuality.high ? 10 : 6));
          expect(scale(), inExclusiveRange(0, .75));
          expect(
            tester.widget<FractionalTranslation>(numbers.first).translation.dy,
            greaterThan(0),
          );
        }
        await render(1, done: true, reduced: true);
        expect(scale(), .75);
        expect(sparks, findsNothing);
        expect(numbers, findsNothing);
        await render(2, done: true);
        await tester.pumpAndSettle();
        expect(sparks, findsNothing);
        expect(scale(), .75);
        expect(find.text('9 days'), findsOneWidget);
      },
    );
  }
}
