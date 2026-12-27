import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/dearly_icons.dart';
import '../../../../core/widgets/dearly_preset_avatars.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/dearly_duo.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/pastel_selector.dart';
import '../../../../core/widgets/profile_preview_sheet.dart';
import '../../domain/play_models.dart';
import 'play_controls.dart';

/// Partitions Most Likely rounds into open/unanswered (`bothVotedAt == null`)
/// vs revealed/answered (`bothVotedAt != null`).
///
/// When [myUserId] is supplied, open rounds that still need the current user's
/// vote are placed ahead of rounds waiting on their partner so nothing gets
/// buried.
({List<LikelyRound> unanswered, List<LikelyRound> answered})
partitionLikelyRounds(
  List<LikelyRound> rounds, {
  Set<String> keepInUnansweredIds = const {},
  String? myUserId,
}) {
  final needsMyVote = <LikelyRound>[];
  final waitingOnPartner = <LikelyRound>[];
  final answered = <LikelyRound>[];
  for (final round in rounds) {
    if (!round.isRevealed || keepInUnansweredIds.contains(round.id)) {
      if (myUserId != null &&
          !round.isRevealed &&
          round.voteFor(myUserId) == null) {
        needsMyVote.add(round);
      } else {
        waitingOnPartner.add(round);
      }
    }
    if (round.isRevealed) {
      answered.add(round);
    }
  }
  return (
    unanswered: [...needsMyVote, ...waitingOnPartner],
    answered: answered,
  );
}

class MostLikelyView extends StatefulWidget {
  const MostLikelyView({
    super.key,
    required this.rounds,
    required this.myUserId,
    required this.partnerUserId,
    required this.myName,
    required this.partnerName,
    required this.myAvatarEmoji,
    required this.partnerAvatarEmoji,
    this.myAvatarUrl,
    this.partnerAvatarUrl,
    this.myProfilePreview,
    this.partnerProfilePreview,
    required this.onCreatePresetRound,
    required this.onCreateCustomRound,
    required this.onSubmitVote,
    required this.onDeleteRound,
    this.nowProvider,
  });

  final List<LikelyRound> rounds;
  final String? myUserId;
  final String? partnerUserId;
  final String myName;
  final String partnerName;
  final String myAvatarEmoji;
  final String partnerAvatarEmoji;
  final String? myAvatarUrl;
  final String? partnerAvatarUrl;
  final ProfilePreviewData? myProfilePreview;
  final ProfilePreviewData? partnerProfilePreview;
  final Future<void> Function() onCreatePresetRound;
  final Future<void> Function(String customPrompt) onCreateCustomRound;
  final Future<void> Function(
    String roundId, {
    String? pickedUserId,
    bool isNobody,
  })
  onSubmitVote;
  final Future<void> Function(String roundId) onDeleteRound;
  final DateTime Function()? nowProvider;

  @override
  State<MostLikelyView> createState() => _MostLikelyViewState();
}

class _MostLikelyViewState extends State<MostLikelyView> {
  bool _creating = false;
  int _filterTab = 0; // 0 = Unanswered, 1 = Answered
  int _filterReplayToken = 0;
  final Set<String> _votingRoundIds = <String>{};
  // Keep rounds just voted on visible in Unanswered so couples immediately see
  // the reveal card without it vanishing mid-tap.
  final Set<String> _revealedHere = <String>{};
  Timer? _cooldownTimer;

  DateTime _currentTime() => (widget.nowProvider ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _syncCooldownTimer();
  }

  @override
  void didUpdateWidget(covariant MostLikelyView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncCooldownTimer();
  }

  void _syncCooldownTimer() {
    final remaining = likelyPresetCooldownRemaining(
      widget.rounds,
      now: _currentTime(),
    );
    if (remaining > Duration.zero && _cooldownTimer == null) {
      _cooldownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (!mounted) return;
        final next = likelyPresetCooldownRemaining(
          widget.rounds,
          now: _currentTime(),
        );
        if (next <= Duration.zero) {
          _cooldownTimer?.cancel();
          _cooldownTimer = null;
        }
        setState(() {});
      });
    } else if (remaining <= Duration.zero && _cooldownTimer != null) {
      _cooldownTimer?.cancel();
      _cooldownTimer = null;
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _handlePresetRound() async {
    if (_creating) return;
    context.impactFeedback(strong: true);
    setState(() => _creating = true);
    try {
      await widget.onCreatePresetRound();
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _openCustomPromptSheet() async {
    final prompt = await _CustomLikelyPromptSheet.show(context);
    if (prompt == null || prompt.trim().isEmpty || !mounted) return;
    setState(() => _creating = true);
    try {
      await widget.onCreateCustomRound(prompt.trim());
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _handleVote(
    String roundId, {
    String? pickedUserId,
    bool isNobody = false,
  }) async {
    if (_votingRoundIds.contains(roundId)) return;
    context.selectionFeedback();
    setState(() {
      _votingRoundIds.add(roundId);
      _revealedHere.add(roundId);
    });
    try {
      await widget.onSubmitVote(
        roundId,
        pickedUserId: pickedUserId,
        isNobody: isNobody,
      );
    } finally {
      if (mounted) {
        setState(() => _votingRoundIds.remove(roundId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final summary = LikelyAgreementSummary.fromRounds(widget.rounds);
    final openCount = countOpenLikelyRounds(widget.rounds);
    final atOpenLimit = !canCreateLikelyRound(widget.rounds);
    final presetCooldown = likelyPresetCooldownRemaining(
      widget.rounds,
      now: _currentTime(),
    );
    final presetCoolingDown = presetCooldown > Duration.zero;
    final split = partitionLikelyRounds(
      widget.rounds,
      keepInUnansweredIds: _revealedHere,
      myUserId: widget.myUserId,
    );
    final visibleRounds = _filterTab == 0 ? split.unanswered : split.answered;
    final parentReplayToken = CozyReplayScope.maybeOf(context) ?? 0;

    return SliverList.list(
      children: [
        const PlayHowItWorksBanner(
          glyph: DearlyGlyph.community,
          tipId: 'play_likely_tip',
          text: 'Vote secretly — both picks unlock together once you both choose!',
        ),
        const SizedBox(height: 8),
        CozyEntrance(
          child: PastelCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Who’s More Likely To?', style: text.titleLarge),
                const SizedBox(height: 2),
                Text(
                  summary.revealedCount > 0
                      ? 'Agreed on ${summary.agreedCount} of ${summary.revealedCount} rounds (${summary.agreementPercent}%)'
                      : 'Pick in secret. Both votes open together!',
                  style: text.bodySmall,
                ),
                if (atOpenLimit) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceSoft,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.hourglass_bottom_rounded,
                          size: 18,
                          color: palette.emphasis,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Finish your open rounds first before starting a new one! ($openCount/$kMaxOpenLikelyRounds open)',
                            style: text.bodySmall?.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (presetCoolingDown) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceSoft,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: palette.emphasis,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Fresh preset drop in ${PlayDropWindow.formatCountdown(presetCooldown)} — write a Custom prompt anytime!',
                            style: text.bodySmall?.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                OverflowBar(
                  spacing: 8,
                  overflowSpacing: 8,
                  alignment: MainAxisAlignment.center,
                  overflowAlignment: OverflowBarAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      onPressed: (_creating || atOpenLimit || presetCoolingDown)
                          ? null
                          : _handlePresetRound,
                      icon: Icon(
                        _creating
                            ? Icons.hourglass_top_rounded
                            : presetCoolingDown
                            ? Icons.schedule_rounded
                            : Icons.auto_awesome_rounded,
                        size: 18,
                      ),
                      label: Text(
                        presetCoolingDown
                            ? 'In ${PlayDropWindow.formatCountdown(presetCooldown)}'
                            : 'New Round',
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                      onPressed: (_creating || atOpenLimit)
                          ? null
                          : _openCustomPromptSheet,
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text('Custom'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (widget.rounds.isEmpty)
          PastelCard(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              children: [
                const DearlyDuo(
                  symbol: Icons.psychology_alt_rounded,
                  width: 96,
                ),
                const SizedBox(height: 14),
                Text(
                  'No rounds yet!',
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Tap “New Round” for a playful preset or write your own “Who’s more likely to…” prompt.',
                  style: text.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else ...[
          if (split.answered.isNotEmpty || _filterTab != 0) ...[
            PastelSelector(
              icons: const [DearlyGlyph.lock, DearlyGlyph.letter],
              labels: [
                'Unanswered ($openCount)',
                'Answered (${split.answered.length})',
              ],
              selectedIndex: _filterTab,
              dots: [openCount > 0 && _filterTab != 0, false],
              onChanged: (idx) {
                if (_filterTab == idx) return;
                setState(() {
                  _filterTab = idx;
                  _filterReplayToken++;
                  if (idx == 1) _revealedHere.clear();
                });
              },
            ),
            const SizedBox(height: 14),
          ],
          CozyReplayScope(
            token: parentReplayToken + _filterReplayToken,
            child: CozyEntrance(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_filterTab == 1 && split.answered.isNotEmpty) ...[
                    _LikelyAgreementSummaryBanner(
                      key: const ValueKey('likely-answered-summary'),
                      summary: summary,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (visibleRounds.isEmpty)
                    PastelCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 28,
                      ),
                      child: Column(
                        children: [
                          Text(
                            _filterTab == 0
                                ? 'All caught up on open rounds! ✨'
                                : 'No answered rounds yet',
                            style: text.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _filterTab == 0
                                ? 'Start a new round above or revisit your ${split.answered.length} answered rounds.'
                                : 'Once you and ${widget.partnerName} both vote, revealed rounds will live right here.',
                            style: text.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                          if (_filterTab == 0 && split.answered.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: () => setState(() {
                                _filterTab = 1;
                                _filterReplayToken++;
                                _revealedHere.clear();
                              }),
                              child: Text(
                                'View Answered (${split.answered.length})',
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    for (var i = 0; i < visibleRounds.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      CozyEntrance(
                        key: ValueKey(visibleRounds[i].id),
                        delayMs: 38 + i * 28,
                        child: _LikelyRoundCard(
                          round: visibleRounds[i],
                          myUserId: widget.myUserId,
                          partnerUserId: widget.partnerUserId,
                          myName: widget.myName,
                          partnerName: widget.partnerName,
                          myAvatarEmoji: widget.myAvatarEmoji,
                          partnerAvatarEmoji: widget.partnerAvatarEmoji,
                          myAvatarUrl: widget.myAvatarUrl,
                          partnerAvatarUrl: widget.partnerAvatarUrl,
                          myProfilePreview: widget.myProfilePreview,
                          partnerProfilePreview: widget.partnerProfilePreview,
                          submitting: _votingRoundIds.contains(
                            visibleRounds[i].id,
                          ),
                          onVote: ({pickedUserId, isNobody = false}) =>
                              _handleVote(
                                visibleRounds[i].id,
                                pickedUserId: pickedUserId,
                                isNobody: isNobody,
                              ),
                          onDelete: () =>
                              widget.onDeleteRound(visibleRounds[i].id),
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _LikelyRoundCard extends StatelessWidget {
  const _LikelyRoundCard({
    required this.round,
    required this.myUserId,
    required this.partnerUserId,
    required this.myName,
    required this.partnerName,
    required this.myAvatarEmoji,
    required this.partnerAvatarEmoji,
    this.myAvatarUrl,
    this.partnerAvatarUrl,
    this.myProfilePreview,
    this.partnerProfilePreview,
    required this.submitting,
    required this.onVote,
    required this.onDelete,
  });

  final LikelyRound round;
  final String? myUserId;
  final String? partnerUserId;
  final String myName;
  final String partnerName;
  final String myAvatarEmoji;
  final String partnerAvatarEmoji;
  final String? myAvatarUrl;
  final String? partnerAvatarUrl;
  final ProfilePreviewData? myProfilePreview;
  final ProfilePreviewData? partnerProfilePreview;
  final bool submitting;
  final void Function({String? pickedUserId, bool isNobody}) onVote;
  final VoidCallback onDelete;

  String _labelForVote(LikelyVote vote) {
    if (vote.isNobody) return 'Nobody 🤷';
    if (vote.pickedUserId == myUserId) return myName;
    return partnerName;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final roundState = round.stateFor(myUserId);
    final myVote = round.voteFor(myUserId);
    final partnerVote = round.partnerVoteFor(myUserId);

    return PastelCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: PlayPill(
                  label: round.isPreset ? 'Preset' : 'Custom',
                  icon: round.isPreset
                      ? Icons.auto_awesome_rounded
                      : Icons.edit_rounded,
                ),
              ),
              IconButton(
                tooltip: 'Delete round',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            round.promptText,
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
          const SizedBox(height: 16),
          PlayReveal(
            child: switch (roundState) {
              LikelyRoundState.unvoted => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _VoteChoiceButton(
                          emoji: myAvatarEmoji,
                          avatarUrl: myAvatarUrl,
                          label: 'Me',
                          fill: palette.surfaceSoft,
                          enabled: !submitting && myUserId != null,
                          onTap: () {
                            if (myUserId != null) {
                              onVote(pickedUserId: myUserId!);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _VoteChoiceButton(
                          emoji: partnerAvatarEmoji,
                          avatarUrl: partnerAvatarUrl,
                          label: partnerName,
                          fill: palette.accentGlow,
                          enabled: !submitting && partnerUserId != null,
                          onTap: () {
                            if (partnerUserId != null) {
                              onVote(pickedUserId: partnerUserId!);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  PlayChoice(
                    onPressed: !submitting
                        ? () => onVote(isNobody: true)
                        : null,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: palette.background,
                        border: Border.all(
                          color: palette.cardBorder,
                          width: 1.2,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Nobody 🤷',
                        style: text.labelLarge?.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              LikelyRoundState.waitingForPartner => Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.surfaceSoft,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.cardBorder, width: 1.2),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: palette.cardSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.cardBorder),
                      ),
                      child: const DearlyIcon(DearlyGlyph.lock),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            myVote != null
                                ? 'You picked ${_labelForVote(myVote)}'
                                : 'Vote sealed!',
                            style: text.titleSmall?.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Sealed until $partnerName votes too ✨',
                            style: text.bodySmall?.copyWith(
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              LikelyRoundState.revealed => Column(
                children: [
                  PlayPill(
                    label: round.agreed == null
                        ? 'Opening votes…'
                        : round.agreedOnNobody
                        ? 'Twins! Neither of you!'
                        : round.agreed!
                        ? 'Twins! You agreed!'
                        : 'Plot twist!',
                    icon: round.agreed == true
                        ? Icons.celebration_rounded
                        : Icons.shuffle_rounded,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _pick(context, 'You picked', myVote)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _pick(
                          context,
                          '$partnerName picked',
                          partnerVote,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            },
          ),
        ],
      ),
    );
  }

  Widget _pick(BuildContext context, String title, LikelyVote? vote) {
    final text = Theme.of(context).textTheme;
    final p = context.dearlyPalette;
    final isNobody = vote?.isNobody == true;
    final me = !isNobody && vote?.pickedUserId == myUserId;
    return Column(
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.titleSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        _AvatarTile(
          emoji: vote == null
              ? '…'
              : isNobody
              ? '🤷'
              : me
              ? myAvatarEmoji
              : partnerAvatarEmoji,
          avatarUrl: (vote == null || isNobody)
              ? null
              : (me ? myAvatarUrl : partnerAvatarUrl),
          profilePreview: (vote == null || isNobody)
              ? null
              : (me ? myProfilePreview : partnerProfilePreview),
          label: vote == null ? '—' : _labelForVote(vote),
          fill: isNobody
              ? p.background
              : me
              ? p.surfaceSoft
              : p.accentGlow,
        ),
      ],
    );
  }
}

class _VoteChoiceButton extends StatelessWidget {
  const _VoteChoiceButton({
    required this.emoji,
    this.avatarUrl,
    required this.label,
    required this.fill,
    required this.enabled,
    required this.onTap,
  });
  final String emoji;
  final String? avatarUrl;
  final String label;
  final Color fill;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PlayChoice(
      onPressed: enabled ? onTap : null,
      child: _AvatarTile(
        emoji: emoji,
        avatarUrl: avatarUrl,
        label: label,
        fill: fill,
      ),
    );
  }
}

class _AvatarTile extends StatelessWidget {
  const _AvatarTile({
    required this.emoji,
    this.avatarUrl,
    this.profilePreview,
    required this.label,
    required this.fill,
  });
  final String emoji;
  final String? avatarUrl;
  final ProfilePreviewData? profilePreview;
  final String label;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: p.cardBorder, width: 1.2),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          if (avatarUrl != null || profilePreview != null)
            DearlyAvatar(
              avatarUrl: avatarUrl,
              size: 54,
              profilePreview: profilePreview,
            )
          else if (emoji == '🤷' || emoji == '…')
            DearlyIconBadge(
              size: 54,
              child: Icon(
                emoji == '🤷'
                    ? Icons.person_off_rounded
                    : Icons.more_horiz_rounded,
              ),
            )
          else
            DearlyPresetAvatar.fromEmoji(emoji, size: 54),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: p.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _LikelyAgreementSummaryBanner extends StatelessWidget {
  const _LikelyAgreementSummaryBanner({super.key, required this.summary});

  final LikelyAgreementSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final plotTwists = (summary.revealedCount - summary.agreedCount).clamp(
      0,
      summary.revealedCount,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surfaceSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.cardBorder, width: 1.2),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const DearlyIcon(DearlyGlyph.medal, size: 22),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '${summary.agreementPercent}% in sync',
                  style: text.titleSmall?.copyWith(
                    color: palette.emphasis,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              PlayPill(
                label: 'Twins: ${summary.agreedCount}',
                icon: Icons.favorite_rounded,
              ),
              PlayPill(
                label: 'Plot twists: $plotTwists',
                icon: Icons.shuffle_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CustomLikelyPromptSheet extends StatefulWidget {
  const _CustomLikelyPromptSheet();

  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const _CustomLikelyPromptSheet(),
    );
  }

  @override
  State<_CustomLikelyPromptSheet> createState() =>
      _CustomLikelyPromptSheetState();
}

class _CustomLikelyPromptSheetState extends State<_CustomLikelyPromptSheet> {
  final TextEditingController _controller = TextEditingController(
    text: 'Who’s more likely to ',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final clean = _controller.text.trim();
    if (clean.isEmpty) return;
    Navigator.of(context).pop(clean);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 4, 24, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Write a Custom Prompt', style: text.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Make it playful, specific, or an inside joke just for you two.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: LikelyRound.maxPromptLength,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Prompt',
              hintText: 'Who’s more likely to adopt three golden retrievers?',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: _submit, child: const Text('Start Round')),
        ],
      ),
    );
  }
}
