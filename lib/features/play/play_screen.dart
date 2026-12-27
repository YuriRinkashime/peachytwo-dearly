import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/cozy_motion.dart';
import '../../core/widgets/dearly_avatar.dart';
import '../../core/widgets/pastel_card.dart';
import '../../core/widgets/profile_preview_sheet.dart';
import '../../core/widgets/swipe_section.dart';
import '../onboarding/presentation/couple_state_provider.dart';
import 'domain/play_models.dart';
import 'presentation/play_providers.dart';
import 'presentation/widgets/daily_question_view.dart';
import 'presentation/widgets/finish_sentence_view.dart';
import 'presentation/widgets/know_me_trivia_view.dart';
import 'presentation/widgets/most_likely_view.dart';
import 'presentation/widgets/this_or_that_view.dart';

class PlayScreen extends ConsumerStatefulWidget {
  const PlayScreen({super.key});

  @override
  ConsumerState<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<PlayScreen> {
  static const int _tabCount = 5;

  late final PageController _tabPageController = PageController(
    initialPage: _activeTab,
  );
  RefreshIndicatorStatus? _refreshStatus;
  // 0 = Daily, 1 = This or That, 2 = Finish It, 3 = Most Likely, 4 = Trivia
  int _activeTab = 0;
  final List<int> _tabReplayTokens = List<int>.filled(_tabCount, 0);

  @override
  void dispose() {
    _tabPageController.dispose();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(dailyPromptProvider.notifier).refresh(),
      ref.read(coupleStreakProvider.notifier).refresh(),
      ref.read(pastDailyPromptsProvider.notifier).refresh(),
      ref.read(totSessionProvider.notifier).refresh(),
      ref.read(pastTotSessionsProvider.notifier).refresh(),
      ref.read(sentenceRoundProvider.notifier).refresh(),
      ref.read(pastSentenceRoundsProvider.notifier).refresh(),
      ref.read(likelyRoundsProvider.notifier).refresh(),
      ref.read(coupleTriviaProvider.notifier).refresh(),
    ]);
  }

  void _selectTab(int nextIndex) {
    final clamped = nextIndex.clamp(0, _tabCount - 1);
    if (clamped == _activeTab) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _activeTab = clamped;
      _refreshStatus = null;
      _tabReplayTokens[clamped]++;
    });
    if (_tabPageController.hasClients) {
      _tabPageController.jumpToPage(clamped);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
        snackBarAnimationStyle: context.reduceMotion
            ? AnimationStyle.noAnimation
            : null,
      );
  }

  Future<void> _handleDailySubmit(String answerText) async {
    try {
      await ref.read(dailyPromptProvider.notifier).submitAnswer(answerText);
    } catch (_) {
      _showSnack('Couldn’t save your answer right now. Try again!');
    }
  }

  Future<void> _handleTotSubmit(Map<String, String> answers) async {
    try {
      await ref.read(totSessionProvider.notifier).submitAnswers(answers);
    } catch (_) {
      _showSnack('Couldn’t seal your picks right now. Try again!');
    }
  }

  Future<void> _handleSentenceSubmit(String answerText) async {
    try {
      await ref.read(sentenceRoundProvider.notifier).submitAnswer(answerText);
    } catch (_) {
      _showSnack('Couldn’t seal your ending right now. Try again!');
    }
  }

  Future<void> _handleCreateLikelyRound({String? customPrompt}) async {
    try {
      await ref
          .read(likelyRoundsProvider.notifier)
          .createRound(customPrompt: customPrompt);
    } catch (error) {
      final msg = error is PostgrestException
          ? error.message
          : error.toString();
      final cooldownSeconds = parseLikelyPresetCooldownSeconds(msg);
      if (cooldownSeconds != null) {
        final label = PlayDropWindow.formatCountdown(
          Duration(seconds: cooldownSeconds),
        );
        _showSnack(
          'Fresh preset drop in $label — try a Custom prompt meanwhile!',
        );
      } else if (msg.contains('TOO_MANY_OPEN_ROUNDS')) {
        _showSnack('Finish your open rounds first before starting a new one!');
      } else {
        _showSnack('Couldn’t start a new round right now.');
      }
    }
  }

  Future<void> _handleLikelyVote(
    String roundId, {
    String? pickedUserId,
    bool isNobody = false,
  }) async {
    try {
      await ref
          .read(likelyRoundsProvider.notifier)
          .submitVote(
            roundId: roundId,
            pickedUserId: pickedUserId,
            isNobody: isNobody,
          );
    } catch (_) {
      _showSnack('Couldn’t record your vote right now.');
    }
  }

  Future<void> _handleDeleteLikelyRound(String roundId) async {
    try {
      await ref.read(likelyRoundsProvider.notifier).deleteRound(roundId);
    } catch (_) {
      _showSnack('Couldn’t delete that round right now.');
    }
  }

  Future<void> _handleCreateTrivia({
    required String questionText,
    required List<String> options,
    required int correctIndex,
  }) async {
    try {
      await ref
          .read(coupleTriviaProvider.notifier)
          .createQuestion(
            questionText: questionText,
            options: options,
            correctIndex: correctIndex,
          );
      _showSnack('Trivia sent to your partner! 🎯');
    } catch (_) {
      _showSnack('Couldn’t send that trivia question right now.');
    }
  }

  Future<void> _handleTriviaGuess(String triviaId, int guessedIndex) async {
    try {
      await ref
          .read(coupleTriviaProvider.notifier)
          .submitGuess(triviaId: triviaId, guessedIndex: guessedIndex);
      if (mounted && _activeTab == 4) context.impactFeedback();
    } catch (_) {
      _showSnack('Couldn’t submit your guess right now.');
    }
  }

  Future<void> _handleDeleteTrivia(String triviaId) async {
    try {
      await ref.read(coupleTriviaProvider.notifier).deleteQuestion(triviaId);
    } catch (_) {
      _showSnack('Couldn’t delete that trivia question right now.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final myUserId = ref.watch(playCurrentUserIdProvider);
    final couple = session?.couple;
    final partnerUserId = myUserId == null
        ? null
        : couple?.partnerIdFor(myUserId);
    final myName = (session?.profile?.nickname?.isNotEmpty ?? false)
        ? session!.profile!.nickname!
        : 'You';
    final partnerName = (session?.partnerProfile?.nickname?.isNotEmpty ?? false)
        ? session!.partnerProfile!.nickname!
        : 'your partner';
    final myAvatarEmoji = avatarEmojiFromProfile(
      session?.profile,
      fallback: '🐰',
    );
    final partnerAvatarEmoji = avatarEmojiFromProfile(
      session?.partnerProfile,
      fallback: '🧸',
    );
    final myProfilePreview = session?.profile == null
        ? null
        : ProfilePreviewData.fromUserProfile(
            session!.profile!,
            isSelf: true,
            isPartner: false,
          );
    final partnerProfilePreview = session?.partnerProfile == null
        ? null
        : ProfilePreviewData.fromUserProfile(
            session!.partnerProfile!,
            isSelf: false,
            isPartner: true,
          );

    final dailyAsync = ref.watch(dailyPromptProvider);
    final totAsync = ref.watch(totSessionProvider);
    final sentenceAsync = ref.watch(sentenceRoundProvider);
    final likelyAsync = ref.watch(likelyRoundsProvider);
    final triviaAsync = ref.watch(coupleTriviaProvider);

    final waitingDots = PlayWaitingDots.compute(
      myUserId: myUserId,
      partnerAId: couple?.partnerAId,
      partnerBId: couple?.partnerBId,
      dailyPrompt: dailyAsync.asData?.value,
      totSession: totAsync.asData?.value,
      sentenceRound: sentenceAsync.asData?.value,
      likelyRounds: likelyAsync.asData?.value ?? const [],
      triviaItems: triviaAsync.asData?.value ?? const [],
    );

    final streak =
        ref.watch(coupleStreakProvider).asData?.value ?? CoupleStreak.empty('');
    final liveStreak = StreakCalculator.effectiveCurrentStreak(
      streak: streak,
      today: DateTime.now(),
    );

    final text = Theme.of(context).textTheme;
    final parentReplayToken = CozyReplayScope.maybeOf(context) ?? 0;
    Widget mode(int index, Widget sliver) => TickerMode(
      enabled: _activeTab == index,
      child: CozyReplayScope(
        token: parentReplayToken + _tabReplayTokens[index],
        child: _KeepAlivePlayTab(
          storageKey: PageStorageKey('play-tab-$index'),
          onRefresh: _refreshAll,
          onStatusChange: (status) {
            if (mounted && _activeTab == index) {
              setState(() => _refreshStatus = status);
            }
          },
          sliver: sliver,
        ),
      ),
    );

    final subtitle = switch (_refreshStatus) {
      RefreshIndicatorStatus.drag => 'Pull to refresh',
      RefreshIndicatorStatus.armed => 'Release to refresh',
      RefreshIndicatorStatus.snap ||
      RefreshIndicatorStatus.refresh => 'Refreshing…',
      _ => 'With $partnerName',
    };
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (MediaQuery.viewInsetsOf(context).bottom == 0)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Play Together', style: text.headlineSmall),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (partnerProfilePreview != null) ...[
                            DearlyAvatar(
                              avatarUrl: session?.partnerProfile?.avatarUrl,
                              size: 18,
                              borderWidth: 1,
                              profilePreview: partnerProfilePreview,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Expanded(
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  fit: FlexFit.loose,
                  child: _StreakFlamePill(
                    key: ValueKey(streak.coupleId),
                    currentStreak: liveStreak,
                    bestStreak: streak.longestStreak,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          ScrollingSegments(
            labels: const [
              'Daily',
              'This or That',
              'Finish It',
              'Most Likely',
              'Trivia',
            ],
            dots: waitingDots.tabDots,
            index: _activeTab,
            onChanged: _selectTab,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );

    return DearlyBackground(
      ambient: true,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            header,
            Expanded(
              child: SwipeSection(
                index: _activeTab,
                length: _tabCount,
                onChanged: _selectTab,
                child: PageView(
                  controller: _tabPageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    mode(
                      0,
                      _buildAsyncBody(
                        context: context,
                        asyncValue: dailyAsync,
                        loadingLabel: 'Fetching today’s question…',
                        errorLabel: 'Couldn’t load today’s question',
                        builder: (todayPrompt) => SliverToBoxAdapter(
                          child: CozyEntrance(
                            child: DailyQuestionView(
                              key: ValueKey(todayPrompt?.id),
                              todayPrompt: todayPrompt,
                              pastPrompts:
                                  ref
                                      .watch(pastDailyPromptsProvider)
                                      .asData
                                      ?.value ??
                                  const [],
                              streak: streak,
                              myUserId: myUserId,
                              partnerAId: couple?.partnerAId,
                              partnerBId: couple?.partnerBId,
                              myName: myName,
                              partnerName: partnerName,
                              myAvatarEmoji: myAvatarEmoji,
                              partnerAvatarEmoji: partnerAvatarEmoji,
                              myAvatarUrl: session?.profile?.avatarUrl,
                              partnerAvatarUrl:
                                  session?.partnerProfile?.avatarUrl,
                              myProfilePreview: myProfilePreview,
                              partnerProfilePreview: partnerProfilePreview,
                              onSubmitAnswer: _handleDailySubmit,
                            ),
                          ),
                        ),
                      ),
                    ),
                    mode(
                      1,
                      _buildAsyncBody(
                        context: context,
                        asyncValue: totAsync,
                        loadingLabel: 'Opening your 2-hour pack…',
                        errorLabel: 'Couldn’t load This or That',
                        builder: (totSession) => SliverToBoxAdapter(
                          child: CozyEntrance(
                            child: ThisOrThatView(
                              key: ValueKey(totSession?.id),
                              session: totSession,
                              pastSessions:
                                  ref
                                      .watch(pastTotSessionsProvider)
                                      .asData
                                      ?.value ??
                                  const [],
                              myUserId: myUserId,
                              partnerAId: couple?.partnerAId,
                              partnerBId: couple?.partnerBId,
                              myName: myName,
                              partnerName: partnerName,
                              onSubmitAnswers: _handleTotSubmit,
                              onRefreshDrop: () => ref
                                  .read(totSessionProvider.notifier)
                                  .refresh(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    mode(
                      2,
                      _buildAsyncBody(
                        context: context,
                        asyncValue: sentenceAsync,
                        loadingLabel: 'Fetching your sentence prompt…',
                        errorLabel: 'Couldn’t load Finish My Sentence',
                        builder: (sentenceRound) => SliverToBoxAdapter(
                          child: CozyEntrance(
                            child: FinishSentenceView(
                              key: ValueKey(sentenceRound?.id),
                              currentRound: sentenceRound,
                              pastRounds:
                                  ref
                                      .watch(pastSentenceRoundsProvider)
                                      .asData
                                      ?.value ??
                                  const [],
                              myUserId: myUserId,
                              partnerAId: couple?.partnerAId,
                              partnerBId: couple?.partnerBId,
                              myName: myName,
                              partnerName: partnerName,
                              myAvatarEmoji: myAvatarEmoji,
                              partnerAvatarEmoji: partnerAvatarEmoji,
                              myAvatarUrl: session?.profile?.avatarUrl,
                              partnerAvatarUrl:
                                  session?.partnerProfile?.avatarUrl,
                              myProfilePreview: myProfilePreview,
                              partnerProfilePreview: partnerProfilePreview,
                              onSubmitAnswer: _handleSentenceSubmit,
                              onRefreshDrop: () => ref
                                  .read(sentenceRoundProvider.notifier)
                                  .refresh(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    mode(
                      3,
                      _buildAsyncBody(
                        context: context,
                        asyncValue: likelyAsync,
                        loadingLabel: 'Loading “Most Likely” rounds…',
                        errorLabel: 'Couldn’t load “Most Likely” rounds',
                        builder: (rounds) => MostLikelyView(
                          rounds: rounds,
                          myUserId: myUserId,
                          partnerUserId: partnerUserId,
                          myName: myName,
                          partnerName: partnerName,
                          myAvatarEmoji: myAvatarEmoji,
                          partnerAvatarEmoji: partnerAvatarEmoji,
                          myAvatarUrl: session?.profile?.avatarUrl,
                          partnerAvatarUrl: session?.partnerProfile?.avatarUrl,
                          myProfilePreview: myProfilePreview,
                          partnerProfilePreview: partnerProfilePreview,
                          onCreatePresetRound: () => _handleCreateLikelyRound(),
                          onCreateCustomRound: (prompt) =>
                              _handleCreateLikelyRound(customPrompt: prompt),
                          onSubmitVote: _handleLikelyVote,
                          onDeleteRound: _handleDeleteLikelyRound,
                        ),
                      ),
                    ),
                    mode(
                      4,
                      _buildAsyncBody(
                        context: context,
                        asyncValue: triviaAsync,
                        loadingLabel: 'Loading couple trivia…',
                        errorLabel: 'Couldn’t load couple trivia',
                        builder: (items) => KnowMeTriviaView(
                          items: items,
                          score: ref.watch(triviaScoreProvider),
                          myUserId: myUserId,
                          myName: myName,
                          partnerName: partnerName,
                          onCreateQuestion: _handleCreateTrivia,
                          onSubmitGuess: _handleTriviaGuess,
                          onDeleteQuestion: _handleDeleteTrivia,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAsyncBody<T>({
    required BuildContext context,
    required AsyncValue<T> asyncValue,
    required String loadingLabel,
    required String errorLabel,
    required Widget Function(T data) builder,
  }) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    if (asyncValue.isLoading && !asyncValue.hasValue) {
      return SliverToBoxAdapter(
        child: PastelCard(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Column(
            children: [
              Icon(Icons.hourglass_top_rounded, color: palette.emphasis),
              const SizedBox(height: 14),
              Text(loadingLabel, style: text.titleMedium),
            ],
          ),
        ),
      );
    }

    if (asyncValue.hasError && !asyncValue.hasValue) {
      return SliverToBoxAdapter(
        child: PastelCard(
          child: Column(
            children: [
              Icon(
                Icons.cloud_off_rounded,
                size: 36,
                color: palette.primaryDeep,
              ),
              const SizedBox(height: 10),
              Text(
                errorLabel,
                style: text.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              FilledButton(onPressed: _refreshAll, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    return builder(asyncValue.requireValue);
  }
}

/// Preserves scroll position and form state across Play tab switches.
class _KeepAlivePlayTab extends StatefulWidget {
  const _KeepAlivePlayTab({
    required this.storageKey,
    required this.onRefresh,
    required this.onStatusChange,
    required this.sliver,
  });

  final PageStorageKey<String> storageKey;
  final Future<void> Function() onRefresh;
  final ValueChanged<RefreshIndicatorStatus?> onStatusChange;
  final Widget sliver;

  @override
  State<_KeepAlivePlayTab> createState() => _KeepAlivePlayTabState();
}

class _KeepAlivePlayTabState extends State<_KeepAlivePlayTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator.noSpinner(
      onRefresh: widget.onRefresh,
      onStatusChange: widget.onStatusChange,
      child: CustomScrollView(
        key: widget.storageKey,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, context.bottomNavClearance),
            sliver: widget.sliver,
          ),
        ],
      ),
    );
  }
}

class _StreakFlamePill extends StatefulWidget {
  const _StreakFlamePill({
    super.key,
    required this.currentStreak,
    required this.bestStreak,
  });
  final int currentStreak;
  final int bestStreak;

  @override
  State<_StreakFlamePill> createState() => _StreakFlamePillState();
}

class _StreakFlamePillState extends State<_StreakFlamePill>
    with SingleTickerProviderStateMixin {
  late final _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.07,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.07,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 60,
    ),
  ]).animate(_bounce);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!context.ultraMotion && _bounce.isAnimating) _bounce.reset();
  }

  @override
  void didUpdateWidget(_StreakFlamePill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentStreak != oldWidget.currentStreak ||
        widget.bestStreak != oldWidget.bestStreak) {
      if (context.ultraMotion) _bounce.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Color.lerp(p.surfaceSoft, p.accentGlow, .55),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.local_fire_department_rounded,
            color: p.emphasis,
            size: 25,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CozyCount(
                  value: widget.currentStreak,
                  format: (n) => '$n day streak',
                  style: text.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  decoration: ShapeDecoration(
                    color: p.cardSurface,
                    shape: const StadiumBorder(),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: Text(
                    'Best ${widget.bestStreak}',
                    style: text.labelSmall?.copyWith(color: p.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!context.ultraMotion) return pill;
    return RepaintBoundary(
      child: ScaleTransition(
        scale: _scale,
        child: RepaintBoundary(child: pill),
      ),
    );
  }
}
