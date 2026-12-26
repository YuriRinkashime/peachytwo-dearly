import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_preset_avatars.dart';
import '../../../../core/widgets/dearly_duo.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/profile_preview_sheet.dart';
import '../../domain/play_models.dart';
import '../../../../core/widgets/dearly_icons.dart';
import 'play_controls.dart';

class FinishSentenceView extends StatefulWidget {
  const FinishSentenceView({
    super.key,
    required this.currentRound,
    required this.pastRounds,
    required this.myUserId,
    required this.partnerAId,
    required this.partnerBId,
    required this.myName,
    required this.partnerName,
    required this.myAvatarEmoji,
    required this.partnerAvatarEmoji,
    this.myAvatarUrl,
    this.partnerAvatarUrl,
    this.myProfilePreview,
    this.partnerProfilePreview,
    required this.onSubmitAnswer,
    this.onRefreshDrop,
    this.nowProvider,
  });

  final SentenceRound? currentRound;
  final List<SentenceRound> pastRounds;
  final String? myUserId;
  final String? partnerAId;
  final String? partnerBId;
  final String myName;
  final String partnerName;
  final String myAvatarEmoji;
  final String partnerAvatarEmoji;
  final String? myAvatarUrl;
  final String? partnerAvatarUrl;
  final ProfilePreviewData? myProfilePreview;
  final ProfilePreviewData? partnerProfilePreview;
  final Future<void> Function(String answerText) onSubmitAnswer;
  final VoidCallback? onRefreshDrop;
  final DateTime Function()? nowProvider;

  @override
  State<FinishSentenceView> createState() => _FinishSentenceViewState();
}

class _FinishSentenceViewState extends State<FinishSentenceView> {
  final TextEditingController _controller = TextEditingController();
  bool _submitting = false;
  bool _archiveExpanded = false;

  @override
  void didUpdateWidget(covariant FinishSentenceView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final prev = oldWidget.currentRound;
    final next = widget.currentRound;
    if (prev?.id != next?.id) {
      _controller.clear();
      _submitting = false;
    } else if (prev != null &&
        next != null &&
        !prev.isRevealed &&
        next.isRevealed) {
      context.impactFeedback(strong: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _submitting) return;
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      await widget.onSubmitAnswer(text);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final round = widget.currentRound;

    if (round == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PlayHowItWorksBanner(
            glyph: DearlyGlyph.pen,
            tipId: 'play_sentence_tip',
            text: 'Finish the sentence secretly — both endings unlock side by side every 2 hours!',
          ),
          const SizedBox(height: 12),
          PastelCard(
            child: Column(
              children: [
                const DearlyDuo(symbol: Icons.edit_note_rounded, width: 96),
                const SizedBox(height: 10),
                Text('Fresh sentence drop loading', style: text.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Pull down to refresh your 2-hour Finish My Sentence prompt.',
                  style: text.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final roundState = round.stateFor(
      myUserId: widget.myUserId,
      partnerAId: widget.partnerAId,
      partnerBId: widget.partnerBId,
    );
    final partnerAnsweredFirst =
        roundState == SentenceRoundState.unanswered &&
        round.hasPartnerAnswered(
          myUserId: widget.myUserId,
          partnerAId: widget.partnerAId,
          partnerBId: widget.partnerBId,
        );
    final myAnswer = round.answerFor(widget.myUserId);
    final partnerAnswer = round.partnerAnswerFor(widget.myUserId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PlayHowItWorksBanner(
          glyph: DearlyGlyph.pen,
          tipId: 'play_sentence_tip',
          text: 'Finish the sentence secretly — both endings unlock side by side every 2 hours!',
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
                  PlayPill(
                    label: round.category.label,
                    icon: Icons.edit_note_rounded,
                  ),
                  PlayDropCountdownPill(
                    prefix: 'Next prompt in',
                    nowProvider: widget.nowProvider,
                    onWindowRolledOver: widget.onRefreshDrop,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.cardBorder, width: 1.2),
                ),
                child: Column(
                  children: [
                    Text(
                      'FINISH MY SENTENCE',
                      style: text.labelSmall?.copyWith(
                        color: palette.emphasis,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      round.promptText,
                      textAlign: TextAlign.center,
                      style: text.headlineSmall?.copyWith(
                        height: 1.3,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              PlayReveal(
                child: switch (roundState) {
                  SentenceRoundState.unanswered => _UnansweredSentenceBody(
                    key: ValueKey('sentence-unanswered-${round.id}'),
                    controller: _controller,
                    partnerName: widget.partnerName,
                    partnerAnsweredFirst: partnerAnsweredFirst,
                    submitting: _submitting,
                    onSubmit: _handleSubmit,
                  ),
                  SentenceRoundState.waitingForPartner => _WaitingSentenceBody(
                    key: ValueKey('sentence-waiting-${round.id}'),
                    promptText: round.promptText,
                    myName: widget.myName,
                    myAvatarEmoji: widget.myAvatarEmoji,
                    myAvatarUrl: widget.myAvatarUrl,
                    myAnswerText: myAnswer?.answerText ?? '',
                    partnerName: widget.partnerName,
                  ),
                  SentenceRoundState.revealed => _RevealedKeepsakeBody(
                    key: ValueKey('sentence-revealed-${round.id}'),
                    myName: widget.myName,
                    myAvatarEmoji: widget.myAvatarEmoji,
                    myAvatarUrl: widget.myAvatarUrl,
                    myAnswerText: myAnswer?.answerText ?? '',
                    partnerName: widget.partnerName,
                    partnerAvatarEmoji: widget.partnerAvatarEmoji,
                    partnerAvatarUrl: widget.partnerAvatarUrl,
                    myProfilePreview: widget.myProfilePreview,
                    partnerProfilePreview: widget.partnerProfilePreview,
                    partnerAnswerText: partnerAnswer?.answerText ?? '',
                  ),
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _PastSentencesArchive(
          pastRounds: widget.pastRounds,
          expanded: _archiveExpanded,
          myUserId: widget.myUserId,
          myName: widget.myName,
          partnerName: widget.partnerName,
          onToggle: () {
            context.selectionFeedback();
            setState(() => _archiveExpanded = !_archiveExpanded);
          },
        ),
      ],
    );
  }
}

class _UnansweredSentenceBody extends StatelessWidget {
  const _UnansweredSentenceBody({
    super.key,
    required this.controller,
    required this.partnerName,
    required this.partnerAnsweredFirst,
    required this.submitting,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final String partnerName;
  final bool partnerAnsweredFirst;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (partnerAnsweredFirst) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: palette.accentGlow.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.cardBorder),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.mail_lock_rounded,
                  size: 18,
                  color: palette.emphasis,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$partnerName sealed their ending — write yours to unlock both!',
                    style: text.bodySmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: controller,
          readOnly: submitting,
          maxLines: 3,
          minLines: 2,
          maxLength: SentenceAnswer.maxAnswerLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Finish the sentence…',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: submitting ? null : onSubmit,
          icon: Icon(
            submitting ? Icons.hourglass_top_rounded : Icons.mail_lock_rounded,
            size: 19,
          ),
          label: Text(submitting ? 'Sealing ending…' : 'Seal My Ending'),
        ),
      ],
    );
  }
}

class _WaitingSentenceBody extends StatelessWidget {
  const _WaitingSentenceBody({
    super.key,
    required this.promptText,
    required this.myName,
    required this.myAvatarEmoji,
    this.myAvatarUrl,
    required this.myAnswerText,
    required this.partnerName,
  });

  final String promptText;
  final String myName;
  final String myAvatarEmoji;
  final String? myAvatarUrl;
  final String myAnswerText;
  final String partnerName;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KeepsakeColumnCard(
          name: 'You ($myName)',
          avatarEmoji: myAvatarEmoji,
          avatarUrl: myAvatarUrl,
          answerText: myAnswerText,
          fill: palette.background,
        ),
        const SizedBox(height: 12),
        Container(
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
                child: Icon(
                  Icons.lock_clock_rounded,
                  size: 20,
                  color: palette.primaryDeep,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Waiting on $partnerName',
                      style: text.titleSmall?.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Both endings unlock side by side once $partnerName replies ✨',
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
      ],
    );
  }
}

class _RevealedKeepsakeBody extends StatelessWidget {
  const _RevealedKeepsakeBody({
    super.key,
    required this.myName,
    required this.myAvatarEmoji,
    this.myAvatarUrl,
    required this.myAnswerText,
    required this.partnerName,
    required this.partnerAvatarEmoji,
    this.partnerAvatarUrl,
    this.myProfilePreview,
    this.partnerProfilePreview,
    required this.partnerAnswerText,
  });

  final String myName;
  final String myAvatarEmoji;
  final String? myAvatarUrl;
  final String myAnswerText;
  final String partnerName;
  final String partnerAvatarEmoji;
  final String? partnerAvatarUrl;
  final ProfilePreviewData? myProfilePreview;
  final ProfilePreviewData? partnerProfilePreview;
  final String partnerAnswerText;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: PlayPill(
            label: 'Keepsake Unlocked • +1 Peach Treat',
            icon: Icons.auto_awesome_rounded,
            fill: palette.accentGlow,
          ),
        ),
        const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _KeepsakeColumnCard(
                  name: myName,
                  avatarEmoji: myAvatarEmoji,
                  avatarUrl: myAvatarUrl,
                  profilePreview: myProfilePreview,
                  answerText: myAnswerText,
                  fill: palette.background,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KeepsakeColumnCard(
                  name: partnerName,
                  avatarEmoji: partnerAvatarEmoji,
                  avatarUrl: partnerAvatarUrl,
                  profilePreview: partnerProfilePreview,
                  answerText: partnerAnswerText,
                  fill: palette.surfaceSoft,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KeepsakeColumnCard extends StatelessWidget {
  const _KeepsakeColumnCard({
    required this.name,
    required this.avatarEmoji,
    this.avatarUrl,
    this.profilePreview,
    required this.answerText,
    required this.fill,
  });

  final String name;
  final String avatarEmoji;
  final String? avatarUrl;
  final ProfilePreviewData? profilePreview;
  final String answerText;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.cardBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (avatarUrl != null || profilePreview != null)
                DearlyAvatar(
                  avatarUrl: avatarUrl,
                  size: 24,
                  borderWidth: 1,
                  profilePreview: profilePreview,
                )
              else
                DearlyPresetAvatar.fromEmoji(avatarEmoji, size: 26),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(color: palette.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '“…$answerText”',
            style: text.bodyMedium?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _PastSentencesArchive extends StatelessWidget {
  const _PastSentencesArchive({
    required this.pastRounds,
    required this.expanded,
    required this.myUserId,
    required this.myName,
    required this.partnerName,
    required this.onToggle,
  });

  final List<SentenceRound> pastRounds;
  final bool expanded;
  final String? myUserId;
  final String myName;
  final String partnerName;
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
                    Icons.collections_bookmark_rounded,
                    color: palette.primaryDeep,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Past Sentences (${pastRounds.length})',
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
            if (pastRounds.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'Your completed sentence keepsakes will collect here after each 2-hour drop.',
                  style: text.bodySmall,
                ),
              )
            else
              for (var i = 0; i < pastRounds.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _PastSentenceTile(
                  round: pastRounds[i],
                  myUserId: myUserId,
                  myName: myName,
                  partnerName: partnerName,
                ),
              ],
          ],
        ],
      ),
    );
  }
}

class _PastSentenceTile extends StatelessWidget {
  const _PastSentenceTile({
    required this.round,
    required this.myUserId,
    required this.myName,
    required this.partnerName,
  });

  final SentenceRound round;
  final String? myUserId;
  final String myName;
  final String partnerName;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final myAnswer = round.answerFor(myUserId);
    final partnerAnswer = round.partnerAnswerFor(myUserId);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                round.category.label,
                style: text.labelMedium?.copyWith(
                  color: palette.emphasis,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                round.isRevealed ? 'Unlocked' : 'Incomplete',
                style: text.bodySmall?.copyWith(fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            round.promptText,
            style: text.titleSmall?.copyWith(color: palette.textPrimary),
          ),
          if (round.isRevealed) ...[
            const SizedBox(height: 8),
            if (myAnswer != null)
              Text(
                '$myName: ${myAnswer.answerText}',
                style: text.bodySmall?.copyWith(color: palette.textPrimary),
              ),
            if (partnerAnswer != null) ...[
              const SizedBox(height: 4),
              Text(
                '$partnerName: ${partnerAnswer.answerText}',
                style: text.bodySmall?.copyWith(color: palette.textPrimary),
              ),
            ],
          ] else if (myAnswer != null) ...[
            const SizedBox(height: 6),
            Text(
              'You replied — waiting on $partnerName to unlock.',
              style: text.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
