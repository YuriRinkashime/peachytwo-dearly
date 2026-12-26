import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_duo.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../domain/play_models.dart';
import '../../../../core/widgets/dearly_icons.dart';
import 'play_controls.dart';

class ThisOrThatView extends StatefulWidget {
  const ThisOrThatView({
    super.key,
    required this.session,
    required this.pastSessions,
    required this.myUserId,
    required this.partnerAId,
    required this.partnerBId,
    required this.myName,
    required this.partnerName,
    required this.onSubmitAnswers,
    this.onRefreshDrop,
    this.nowProvider,
  });

  final TotSession? session;
  final List<TotSession> pastSessions;
  final String? myUserId;
  final String? partnerAId;
  final String? partnerBId;
  final String myName;
  final String partnerName;
  final Future<void> Function(Map<String, String> answers) onSubmitAnswers;
  final VoidCallback? onRefreshDrop;
  final DateTime Function()? nowProvider;

  @override
  State<ThisOrThatView> createState() => _ThisOrThatViewState();
}

class _ThisOrThatViewState extends State<ThisOrThatView> {
  final Map<String, String> _picks = <String, String>{};
  int _cardIndex = 0;
  bool _submitting = false;
  bool _archiveExpanded = false;

  @override
  void didUpdateWidget(covariant ThisOrThatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final prev = oldWidget.session;
    final next = widget.session;
    if (prev?.id != next?.id) {
      _picks.clear();
      _cardIndex = 0;
      _submitting = false;
    } else if (prev != null &&
        next != null &&
        !prev.isRevealed &&
        next.isRevealed) {
      context.impactFeedback(strong: true);
    }
  }

  Future<void> _selectChoice(TotPrompt prompt, String choice) async {
    if (_submitting) return;
    final session = widget.session;
    if (session == null) return;

    context.selectionFeedback();
    setState(() {
      _picks[prompt.id] = choice;
    });

    final total = session.prompts.length;
    if (_cardIndex + 1 < total) {
      setState(() => _cardIndex++);
      return;
    }

    // All 5 picks made — seal & submit immediately.
    setState(() => _submitting = true);
    try {
      await widget.onSubmitAnswers(Map<String, String>.from(_picks));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _stepBack() {
    if (_submitting || _cardIndex <= 0) return;
    context.selectionFeedback();
    setState(() => _cardIndex--);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final session = widget.session;

    if (session == null || session.prompts.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PlayHowItWorksBanner(
            glyph: DearlyGlyph.decide,
            tipId: 'play_tot_tip',
            text: 'Tap through 5 rapid picks — your Sync % unlocks together every 2 hours!',
          ),
          const SizedBox(height: 12),
          PastelCard(
            child: Column(
              children: [
                const DearlyDuo(symbol: Icons.bolt_rounded, width: 96),
                const SizedBox(height: 10),
                Text('Fresh pack on the way', style: text.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Pull down to load your 2-hour This or That drop.',
                  style: text.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final sessionState = session.stateFor(
      myUserId: widget.myUserId,
      partnerAId: widget.partnerAId,
      partnerBId: widget.partnerBId,
    );
    final partnerFinishedFirst =
        sessionState == TotSessionState.playing &&
        session.hasPartnerCompleted(
          myUserId: widget.myUserId,
          partnerAId: widget.partnerAId,
          partnerBId: widget.partnerBId,
        );
    final summary = session.syncSummaryFor(widget.myUserId);
    final myAnswer = session.answerFor(widget.myUserId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PlayHowItWorksBanner(
          glyph: DearlyGlyph.decide,
          tipId: 'play_tot_tip',
          text: 'Tap through 5 rapid picks — your Sync % unlocks together every 2 hours!',
        ),
        const SizedBox(height: 12),
        PastelCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  const PlayPill(
                    label: 'This or That',
                    icon: Icons.bolt_rounded,
                  ),
                  PlayDropCountdownPill(
                    nowProvider: widget.nowProvider,
                    onWindowRolledOver: widget.onRefreshDrop,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PlayReveal(
                child: switch (sessionState) {
                  TotSessionState.playing => _PlayingPackBody(
                    key: ValueKey('tot-playing-${session.id}-$_cardIndex'),
                    prompts: session.prompts,
                    cardIndex: _cardIndex.clamp(0, session.prompts.length - 1),
                    picks: _picks,
                    partnerName: widget.partnerName,
                    partnerFinishedFirst: partnerFinishedFirst,
                    submitting: _submitting,
                    onPick: _selectChoice,
                    onBack: _cardIndex > 0 ? _stepBack : null,
                  ),
                  TotSessionState.waitingForPartner => _WaitingPackBody(
                    key: ValueKey('tot-waiting-${session.id}'),
                    prompts: session.prompts,
                    myAnswers: myAnswer?.answers ?? _picks,
                    partnerName: widget.partnerName,
                  ),
                  TotSessionState.revealed => _RevealedSyncBody(
                    key: ValueKey('tot-revealed-${session.id}'),
                    summary: summary,
                    myName: widget.myName,
                    partnerName: widget.partnerName,
                  ),
                },
              ),
            ],
          ),
        ),
        if (widget.pastSessions.isNotEmpty) ...[
          const SizedBox(height: 16),
          _PastTotArchive(
            sessions: widget.pastSessions,
            expanded: _archiveExpanded,
            myUserId: widget.myUserId,
            onToggle: () {
              context.selectionFeedback();
              setState(() => _archiveExpanded = !_archiveExpanded);
            },
          ),
        ],
      ],
    );
  }
}

class _PlayingPackBody extends StatelessWidget {
  const _PlayingPackBody({
    super.key,
    required this.prompts,
    required this.cardIndex,
    required this.picks,
    required this.partnerName,
    required this.partnerFinishedFirst,
    required this.submitting,
    required this.onPick,
    this.onBack,
  });

  final List<TotPrompt> prompts;
  final int cardIndex;
  final Map<String, String> picks;
  final String partnerName;
  final bool partnerFinishedFirst;
  final bool submitting;
  final Future<void> Function(TotPrompt prompt, String choice) onPick;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final current = prompts[cardIndex];
    final currentPick = picks[current.id];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (partnerFinishedFirst) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.accentGlow.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.cardBorder),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.lock_open_rounded,
                  size: 18,
                  color: palette.emphasis,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$partnerName finished this pack! Pick yours to unlock Sync %.',
                    style: text.bodySmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            if (onBack != null)
              IconButton(
                tooltip: 'Previous card',
                visualDensity: VisualDensity.compact,
                onPressed: submitting ? null : onBack,
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 16,
                  color: palette.textPrimary,
                ),
              ),
            Expanded(
              child: Text(
                'Card ${cardIndex + 1} of ${prompts.length} • ${current.category.emoji} ${current.category.label}',
                style: text.labelLarge?.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < prompts.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= cardIndex
                        ? palette.primary
                        : palette.surfaceSoft,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        _TotOptionButton(
          tag: 'THIS',
          emoji: current.emojiA,
          label: current.optionA,
          fill: palette.surfaceSoft,
          selected: currentPick == 'a',
          enabled: !submitting,
          onTap: () => onPick(current, 'a'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Expanded(child: Divider(color: palette.cardBorder)),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  'or',
                  style: text.labelMedium?.copyWith(
                    color: palette.emphasis,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(child: Divider(color: palette.cardBorder)),
            ],
          ),
        ),
        _TotOptionButton(
          tag: 'THAT',
          emoji: current.emojiB,
          label: current.optionB,
          fill: palette.accentGlow,
          selected: currentPick == 'b',
          enabled: !submitting,
          onTap: () => onPick(current, 'b'),
        ),
        if (submitting) ...[
          const SizedBox(height: 12),
          Text(
            'Sealing your 5 picks…',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }
}

class _TotOptionButton extends StatelessWidget {
  const _TotOptionButton({
    required this.tag,
    required this.emoji,
    required this.label,
    required this.fill,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String tag;
  final String emoji;
  final String label;
  final Color fill;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return PlayChoice(
      onPressed: enabled ? onTap : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? palette.primaryDeep : palette.cardBorder,
            width: selected ? 2 : 1.2,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.cardSurface,
                shape: BoxShape.circle,
              ),
              child: Text(
                emoji,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(fontSize: 26),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tag,
                    style: text.labelSmall?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: text.titleMedium?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: palette.textSecondary,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _WaitingPackBody extends StatelessWidget {
  const _WaitingPackBody({
    super.key,
    required this.prompts,
    required this.myAnswers,
    required this.partnerName,
  });

  final List<TotPrompt> prompts;
  final Map<String, String> myAnswers;
  final String partnerName;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: palette.surfaceSoft,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: palette.cardBorder, width: 1.2),
          ),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Icon(
                  Icons.lock_clock_rounded,
                  color: palette.primaryDeep,
                  size: 24,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Your 5 picks are sealed!',
                style: text.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                'Waiting on $partnerName to finish this pack so your Sync % unlocks together ✨',
                style: text.bodySmall?.copyWith(color: palette.textPrimary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Your locked-in choices',
          style: text.labelLarge?.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < prompts.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final prompt = prompts[i];
              final choice = myAnswers[prompt.id] ?? 'a';
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Row(
                  children: [
                    Text(
                      prompt.emojiForChoice(choice),
                      style: const TextStyle(fontSize: 18),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        prompt.labelForChoice(choice),
                        style: text.bodyMedium?.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _RevealedSyncBody extends StatelessWidget {
  const _RevealedSyncBody({
    super.key,
    required this.summary,
    required this.myName,
    required this.partnerName,
  });

  final TotSyncSummary? summary;
  final String myName;
  final String partnerName;

  String _headlineSubtitle(TotSyncSummary s) {
    if (s.syncPercent >= 100) {
      return 'Telepathic soulmates! ${s.matchedCount}/${s.totalCount} identical picks!';
    }
    if (s.syncPercent >= 80) {
      return 'Basically sharing one brain cell! ${s.matchedCount}/${s.totalCount} matches';
    }
    if (s.syncPercent >= 60) {
      return 'Sweet harmony with a dash of spice! ${s.matchedCount}/${s.totalCount} matches';
    }
    return 'Opposites attract — ${s.differenceCount} playful plot twists to debate!';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final s = summary;

    if (s == null) {
      return Text(
        'Opening your Sync %…',
        textAlign: TextAlign.center,
        style: text.titleMedium,
      );
    }

    final matchFill = Color.lerp(
      palette.cardSurface,
      DearlyPalette.matchaCream.primary,
      palette.brightness == Brightness.dark ? 0.28 : 0.42,
    )!;
    final diffFill = Color.lerp(
      palette.cardSurface,
      DearlyPalette.warmPeach.primary,
      palette.brightness == Brightness.dark ? 0.28 : 0.42,
    )!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: palette.accentGlow.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: palette.cardBorder, width: 1.3),
          ),
          child: Column(
            children: [
              Icon(
                Icons.celebration_rounded,
                color: palette.primaryDeep,
                size: 30,
              ),
              const SizedBox(height: 6),
              Text(
                '${s.syncPercent}% In Sync!',
                style: text.headlineSmall?.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                _headlineSubtitle(s),
                style: text.bodySmall?.copyWith(
                  color: palette.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              PlayPill(
                label: '+1 Peach Treat earned together',
                icon: Icons.favorite_rounded,
                fill: palette.cardSurface,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < s.comparisons.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _ComparisonRow(
            comp: s.comparisons[i],
            myName: myName,
            partnerName: partnerName,
            matchFill: matchFill,
            diffFill: diffFill,
          ),
        ],
      ],
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.comp,
    required this.myName,
    required this.partnerName,
    required this.matchFill,
    required this.diffFill,
  });

  final TotPromptComparison comp;
  final String myName;
  final String partnerName;
  final Color matchFill;
  final Color diffFill;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final p = comp.prompt;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PlayPill(
                label: comp.isMatch ? 'In Sync ✨' : 'Plot Twist',
                icon: comp.isMatch
                    ? Icons.check_circle_rounded
                    : Icons.shuffle_rounded,
                fill: comp.isMatch ? matchFill : diffFill,
              ),
              const Spacer(),
              Text(
                '${p.category.emoji} ${p.category.label}',
                style: text.labelSmall?.copyWith(color: palette.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (comp.isMatch)
            Text(
              'Both picked ${p.emojiForChoice(comp.myChoice)} ${p.labelForChoice(comp.myChoice)}',
              style: text.bodyMedium?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            )
          else ...[
            Text(
              '$myName: ${p.emojiForChoice(comp.myChoice)} ${p.labelForChoice(comp.myChoice)}',
              style: text.bodySmall?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '$partnerName: ${p.emojiForChoice(comp.partnerChoice)} ${p.labelForChoice(comp.partnerChoice)}',
              style: text.bodySmall?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PastTotArchive extends StatelessWidget {
  const _PastTotArchive({
    required this.sessions,
    required this.expanded,
    required this.myUserId,
    required this.onToggle,
  });

  final List<TotSession> sessions;
  final bool expanded;
  final String? myUserId;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final duration = context.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return PastelCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.history_rounded,
                    color: palette.primaryDeep,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Past Sync Packs (${sessions.length})',
                      style: text.titleMedium,
                    ),
                  ),
                  RepaintBoundary(
                    child: AnimatedRotation(
                      curve: context.motionCurve,
                      turns: expanded ? 0.5 : 0,
                      duration: duration,
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const SizedBox(height: 10),
            for (var i = 0; i < sessions.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final s = sessions[i];
                  final sum = s.syncSummaryFor(myUserId);
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.slotKey,
                            style: text.labelLarge?.copyWith(
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          sum != null
                              ? '${sum.syncPercent}% In Sync (${sum.matchedCount}/${sum.totalCount})'
                              : 'Incomplete',
                          style: text.bodySmall?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ],
      ),
    );
  }
}
