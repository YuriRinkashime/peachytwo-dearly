import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_preset_avatars.dart';
import '../../../../core/widgets/dearly_duo.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/profile_preview_sheet.dart';
import '../../../onboarding/domain/couple_models.dart';
import '../../domain/play_models.dart';
import '../../../../core/widgets/dearly_icons.dart';
import 'play_controls.dart';

class DailyQuestionView extends StatefulWidget {
  const DailyQuestionView({
    super.key,
    required this.todayPrompt,
    required this.pastPrompts,
    required this.streak,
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
  });

  final DailyPromptEntry? todayPrompt;
  final List<DailyPromptEntry> pastPrompts;
  final CoupleStreak streak;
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

  @override
  State<DailyQuestionView> createState() => _DailyQuestionViewState();
}

class _DailyQuestionViewState extends State<DailyQuestionView> {
  final TextEditingController _controller = TextEditingController();
  bool _submitting = false;
  bool _archiveExpanded = false;

  @override
  void didUpdateWidget(covariant DailyQuestionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.todayPrompt;
    final next = widget.todayPrompt;
    if (previous != null &&
        next != null &&
        previous.id == next.id &&
        !previous.isRevealed &&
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
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final entry = widget.todayPrompt;
    if (entry == null) {
      return PastelCard(
        child: Column(
          children: [
            const DearlyDuo(symbol: Icons.auto_stories_rounded, width: 96),
            const SizedBox(height: 10),
            Text('Today’s question is on its way', style: text.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Pull down to refresh your daily prompt.',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final promptState = entry.stateFor(
      myUserId: widget.myUserId,
      partnerAId: widget.partnerAId,
      partnerBId: widget.partnerBId,
    );
    final partnerAnsweredFirst =
        promptState == DailyPromptState.unanswered &&
        entry.hasPartnerAnswered(
          myUserId: widget.myUserId,
          partnerAId: widget.partnerAId,
          partnerBId: widget.partnerBId,
        );
    final myAnswer = entry.answerFor(widget.myUserId);
    final partnerAnswer = entry.partnerAnswerFor(widget.myUserId);
    final liveStreak = StreakCalculator.effectiveCurrentStreak(
      streak: widget.streak,
      today: DateTime.now(),
    );

    final heroCard = PastelCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              PlayPill(
                label: entry.category.label,
                icon: switch (entry.category) {
                  DailyPromptCategory.sweet => Icons.favorite_rounded,
                  DailyPromptCategory.deep => Icons.nightlight_round,
                  DailyPromptCategory.playful => Icons.auto_awesome_rounded,
                  DailyPromptCategory.future => Icons.rocket_launch_rounded,
                },
              ),
              Text(
                _formatShortDate(entry.promptDate),
                style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Icon(
            Icons.format_quote_rounded,
            color: palette.primaryDeep,
            size: 30,
          ),
          Text(
            entry.promptText,
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(
              height: 1.32,
              letterSpacing: -.4,
            ),
          ),
          const SizedBox(height: 22),
          PlayReveal(
            child: switch (promptState) {
              DailyPromptState.unanswered => _UnansweredBody(
                key: const ValueKey('daily-unanswered'),
                controller: _controller,
                partnerName: widget.partnerName,
                partnerAnsweredFirst: partnerAnsweredFirst,
                submitting: _submitting,
                onSubmit: _handleSubmit,
              ),
              DailyPromptState.waitingForPartner => _WaitingBody(
                key: const ValueKey('daily-waiting'),
                myName: widget.myName,
                myAvatarEmoji: widget.myAvatarEmoji,
                myAvatarUrl: widget.myAvatarUrl,
                myAnswerText: myAnswer?.answerText ?? '',
                partnerName: widget.partnerName,
              ),
              DailyPromptState.revealed => _RevealedBody(
                key: const ValueKey('daily-revealed'),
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
                streakCount: liveStreak,
              ),
            },
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PlayHowItWorksBanner(
          glyph: DearlyGlyph.chat,
          tipId: 'play_daily_tip',
          text: 'Answer today’s question secretly — replies unlock together & grow your streak!',
        ),
        const SizedBox(height: 12),
        heroCard,
        const SizedBox(height: 18),
        _PastAnswersArchive(
          pastPrompts: widget.pastPrompts,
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

class _SealedAnswer extends StatelessWidget {
  const _SealedAnswer({required this.partnerName, required this.partnerFirst});
  final String partnerName;
  final bool partnerFirst;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: p.surfaceSoft,
        border: Border.all(color: p.cardBorder, width: 1.2),
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: CustomPaint(
              painter: _EnvelopePainter(p),
              child: SizedBox(
                width: 108,
                height: 62,
                child: Center(
                  child: Icon(
                    Icons.favorite_rounded,
                    size: 14,
                    color: p.onPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            partnerFirst
                ? '$partnerName sealed an answer'
                : 'Waiting on $partnerName',
            textAlign: TextAlign.center,
            style: text.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            partnerFirst
                ? 'Write yours to open both answers.'
                : 'Your answer stays sealed until you both reply.',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: p.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _EnvelopePainter extends CustomPainter {
  const _EnvelopePainter(this.p);
  final DearlyPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    final paper = RRect.fromRectAndRadius(
      const Rect.fromLTWH(15, 5, 78, 52),
      const Radius.circular(8),
    );
    final fill = Paint();
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = p.primaryDeep;
    canvas.drawRRect(paper, fill..color = p.cardSurface);
    canvas.drawPath(
      Path()
        ..moveTo(18, 54)
        ..lineTo(54, 24)
        ..lineTo(90, 54),
      edge,
    );
    final flap = Path()
      ..moveTo(17, 9)
      ..lineTo(49, 34)
      ..quadraticBezierTo(54, 38, 59, 34)
      ..lineTo(91, 9)
      ..quadraticBezierTo(89, 5, 85, 5)
      ..lineTo(23, 5)
      ..quadraticBezierTo(19, 5, 17, 9)
      ..close();
    canvas.drawPath(flap, fill..color = p.accentGlow);
    canvas.drawPath(flap, edge);
    canvas.drawRRect(paper, edge);
    const center = Offset(54, 31);
    canvas.drawCircle(center, 13, fill..color = p.primaryDeep);
    canvas.drawCircle(center, 11, fill..color = p.primary);
    for (final point in [const Offset(6, 19), const Offset(102, 43)]) {
      canvas.drawPath(
        Path()
          ..moveTo(point.dx, point.dy - 7)
          ..relativeLineTo(2, 5)
          ..relativeLineTo(4, 2)
          ..relativeLineTo(-4, 2)
          ..relativeLineTo(-2, 5)
          ..relativeLineTo(-2, -5)
          ..relativeLineTo(-4, -2)
          ..relativeLineTo(4, -2)
          ..close(),
        fill..color = p.primaryDeep,
      );
    }
  }

  @override
  bool shouldRepaint(_EnvelopePainter oldDelegate) => oldDelegate.p != p;
}

class _UnansweredBody extends StatelessWidget {
  const _UnansweredBody({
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (partnerAnsweredFirst) ...[
          _SealedAnswer(partnerName: partnerName, partnerFirst: true),
          const SizedBox(height: 14),
        ],
        TextField(
          controller: controller,
          readOnly: submitting,
          maxLines: 4,
          minLines: 3,
          maxLength: DailyAnswer.maxAnswerLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Write your answer for $partnerName…',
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
          label: Text(submitting ? 'Sealing answer…' : 'Seal & Submit'),
        ),
      ],
    );
  }
}

class _WaitingBody extends StatelessWidget {
  const _WaitingBody({
    super.key,
    required this.myName,
    required this.myAvatarEmoji,
    this.myAvatarUrl,
    required this.myAnswerText,
    required this.partnerName,
  });

  final String myName;
  final String myAvatarEmoji;
  final String? myAvatarUrl;
  final String myAnswerText;
  final String partnerName;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AnswerBubble(
          label: 'You ($myName)',
          avatarEmoji: myAvatarEmoji,
          avatarUrl: myAvatarUrl,
          answerText: myAnswerText,
          highlighted: false,
        ),
        const SizedBox(height: 14),
        _SealedAnswer(partnerName: partnerName, partnerFirst: false),
      ],
    );
  }
}

class _RevealedBody extends StatelessWidget {
  const _RevealedBody({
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
    required this.streakCount,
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
  final int streakCount;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: palette.accentGlow.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.cardBorder),
          ),
          child: Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                size: 20,
                color: palette.primaryDeep,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  streakCount > 0
                      ? 'Unlocked together! $streakCount-day streak going strong'
                      : 'Unlocked together! Both answers are in',
                  style: text.labelLarge?.copyWith(
                    color: palette.textPrimary,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _AnswerBubble(
          label: 'You ($myName)',
          avatarEmoji: myAvatarEmoji,
          avatarUrl: myAvatarUrl,
          profilePreview: myProfilePreview,
          answerText: myAnswerText,
          highlighted: false,
        ),
        const SizedBox(height: 12),
        _AnswerBubble(
          label: partnerName,
          avatarEmoji: partnerAvatarEmoji,
          avatarUrl: partnerAvatarUrl,
          profilePreview: partnerProfilePreview,
          answerText: partnerAnswerText,
          highlighted: true,
        ),
      ],
    );
  }
}

class _AnswerBubble extends StatelessWidget {
  const _AnswerBubble({
    required this.label,
    required this.avatarEmoji,
    this.avatarUrl,
    this.profilePreview,
    required this.answerText,
    required this.highlighted,
  });

  final String label;
  final String avatarEmoji;
  final String? avatarUrl;
  final ProfilePreviewData? profilePreview;
  final String answerText;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlighted
            ? palette.surfaceSoft.withValues(alpha: 0.9)
            : palette.background,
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
                  size: 26,
                  borderWidth: 1,
                  profilePreview: profilePreview,
                )
              else
                DearlyPresetAvatar.fromEmoji(avatarEmoji, size: 26),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: text.titleSmall)),
            ],
          ),
          const SizedBox(height: 8),
          Text(answerText, style: text.bodyLarge),
        ],
      ),
    );
  }
}

class _PastAnswersArchive extends StatelessWidget {
  const _PastAnswersArchive({
    required this.pastPrompts,
    required this.expanded,
    required this.myUserId,
    required this.myName,
    required this.partnerName,
    required this.onToggle,
  });

  final List<DailyPromptEntry> pastPrompts;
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
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.history_edu_rounded,
                    color: palette.primaryDeep,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Past Answers (${pastPrompts.length})',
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
            const SizedBox(height: 12),
            if (pastPrompts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Your past daily questions and sweet replies will collect here over time.',
                  style: text.bodySmall,
                ),
              )
            else
              for (var i = 0; i < pastPrompts.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _PastPromptTile(
                  entry: pastPrompts[i],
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

class _PastPromptTile extends StatelessWidget {
  const _PastPromptTile({
    required this.entry,
    required this.myUserId,
    required this.myName,
    required this.partnerName,
  });

  final DailyPromptEntry entry;
  final String? myUserId;
  final String myName;
  final String partnerName;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final myAnswer = entry.answerFor(myUserId);
    final partnerAnswer = entry.partnerAnswerFor(myUserId);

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
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(
                '${entry.category.emoji} ${_formatShortDate(entry.promptDate)}',
                style: text.labelMedium?.copyWith(
                  color: palette.emphasis,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                entry.isRevealed ? 'Unlocked' : 'Incomplete',
                style: text.bodySmall?.copyWith(fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            entry.promptText,
            style: text.titleSmall?.copyWith(color: palette.textPrimary),
          ),
          if (entry.isRevealed) ...[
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
              'You answered — waiting on $partnerName to unlock.',
              style: text.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

String _formatShortDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final today = StreakCalculator.dateOnly(DateTime.now());
  final diff = StreakCalculator.dayDifference(date, today);
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return '${months[date.month - 1]} ${date.day}';
}

String avatarEmojiFromProfile(UserProfile? profile, {String fallback = '🍓'}) {
  if (profile?.avatarUrl == null || profile!.avatarUrl!.isEmpty) {
    return fallback;
  }
  return AvatarPreset.fromStorageValue(profile.avatarUrl).emoji;
}
