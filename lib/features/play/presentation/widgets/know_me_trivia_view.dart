import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/dearly_duo.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../domain/play_models.dart';
import 'play_controls.dart';

class KnowMeTriviaView extends StatefulWidget {
  const KnowMeTriviaView({
    super.key,
    required this.items,
    required this.score,
    required this.myUserId,
    required this.myName,
    required this.partnerName,
    required this.onCreateQuestion,
    required this.onSubmitGuess,
    required this.onDeleteQuestion,
  });

  final List<CoupleTrivia> items;
  final TriviaScoreSummary score;
  final String? myUserId;
  final String myName;
  final String partnerName;
  final Future<void> Function({
    required String questionText,
    required List<String> options,
    required int correctIndex,
  })
  onCreateQuestion;
  final Future<void> Function(String triviaId, int guessedIndex) onSubmitGuess;
  final Future<void> Function(String triviaId) onDeleteQuestion;

  @override
  State<KnowMeTriviaView> createState() => _KnowMeTriviaViewState();
}

class _KnowMeTriviaViewState extends State<KnowMeTriviaView> {
  final Set<String> _guessingIds = <String>{};
  // Keep newly answered slips in place until the player leaves this tab.
  final Set<String> _playedHere = <String>{};

  Future<void> _openCreateSheet() async {
    final draft = await _CreateTriviaSheet.show(
      context,
      partnerName: widget.partnerName,
    );
    if (draft == null || !mounted) return;
    await widget.onCreateQuestion(
      questionText: draft.questionText,
      options: draft.options,
      correctIndex: draft.correctIndex,
    );
  }

  Future<void> _handleGuess(String triviaId, int index) async {
    if (_guessingIds.contains(triviaId)) return;
    setState(() {
      _guessingIds.add(triviaId);
      _playedHere.add(triviaId);
    });
    try {
      await widget.onSubmitGuess(triviaId, index);
    } finally {
      if (mounted) {
        setState(() => _guessingIds.remove(triviaId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    final pendingForMe = widget.items
        .where(
          (t) => t.canAnswer(widget.myUserId) || _playedHere.contains(t.id),
        )
        .toList();
    final waitingOnPartner = widget.items
        .where((t) => !t.isAnswered && t.isAuthoredBy(widget.myUserId))
        .toList();
    final answered = widget.items
        .where((t) => t.isAnswered && !_playedHere.contains(t.id))
        .toList();

    return SliverList.list(
      children: [
        const PlayHowItWorksBanner(
          tipId: 'play_trivia_tip',
          text: 'Write a 3-choice quiz about yourself and see if your partner nails it!',
        ),
        const SizedBox(height: 8),
        // Running Couple Trivia Scoreboard
        CozyEntrance(
          child: PastelCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Know Me Trivia', style: text.titleLarge),
                const SizedBox(height: 8),
                _ScorePill(
                  score: widget.score,
                  partnerName: widget.partnerName,
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _openCreateSheet,
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                  label: const Text('Ask Trivia'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        if (widget.items.isEmpty)
          PastelCard(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              children: [
                const DearlyDuo(symbol: Icons.quiz_rounded, width: 96),
                const SizedBox(height: 14),
                Text(
                  'Test how well you know each other!',
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Write a fun 3-choice question about yourself and see if ${widget.partnerName} gets it right.',
                  style: text.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          for (final (title, items) in [
            ('For you', pendingForMe),
            ('Waiting on ${widget.partnerName}', waitingOnPartner),
            ('Answered Trivia', answered),
          ])
            if (items.isNotEmpty) ...[
              Text('$title (${items.length})', style: text.titleMedium),
              const SizedBox(height: 10),
              for (final (i, item) in items.indexed) ...[
                CozyEntrance(
                  key: ValueKey(item.id),
                  delayMs: 38 + i * 28,
                  child: _TriviaCard(
                    item: item,
                    myUserId: widget.myUserId,
                    partnerName: widget.partnerName,
                    submitting: _guessingIds.contains(item.id),
                    onGuess: (idx) => _handleGuess(item.id, idx),
                    onDelete: item.isAuthoredBy(widget.myUserId)
                        ? () => widget.onDeleteQuestion(item.id)
                        : null,
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ],
      ],
    );
  }
}

class _ScorePill extends StatelessWidget {
  const _ScorePill({required this.score, required this.partnerName});
  final TriviaScoreSummary score;
  final String partnerName;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    Widget side(String label, int correct, int count) => Expanded(
      child: Column(
        children: [
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: text.labelMedium?.copyWith(color: p.textPrimary),
          ),
          Text('$correct/$count', style: text.titleMedium),
        ],
      ),
    );
    return Semantics(
      liveRegion: true,
      child: Container(
        decoration: BoxDecoration(
          color: p.surfaceSoft,
          borderRadius: BorderRadius.circular(32),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        child: Row(
          children: [
            side('You', score.myCorrect, score.myAnswered),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 52),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.emoji_events_rounded, color: p.emphasis, size: 22),
                  const SizedBox(height: 2),
                  Text(
                    '${score.accuracyPercent}%',
                    semanticsLabel:
                        'Couple accuracy ${score.accuracyPercent} percent',
                    style: text.titleSmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            side(partnerName, score.partnerCorrect, score.partnerAnswered),
          ],
        ),
      ),
    );
  }
}

// Blend existing matcha and peach accents into the current theme's paper.
Color _feedbackFill(DearlyPalette p, bool correct) {
  final tint = correct
      ? DearlyPalette.matchaCream.primary
      : Color.lerp(
          DearlyPalette.warmPeach.primary,
          DearlyPalette.strawberryMilk.primary,
          .5,
        )!;
  return Color.lerp(
    p.cardSurface,
    tint,
    p.brightness == Brightness.dark ? .28 : .45,
  )!;
}

class _TriviaCard extends StatelessWidget {
  const _TriviaCard({
    required this.item,
    required this.myUserId,
    required this.partnerName,
    required this.submitting,
    required this.onGuess,
    required this.onDelete,
  });

  final CoupleTrivia item;
  final String? myUserId;
  final String partnerName;
  final bool submitting;
  final ValueChanged<int> onGuess;
  final VoidCallback? onDelete;

  static const _letters = ['A', 'B', 'C'];

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final authoredByMe = item.isAuthoredBy(myUserId);
    final canAnswer = item.canAnswer(myUserId);
    final right = item.isCorrect == true;
    final badge = item.isAnswered
        ? PlayPill(
            key: const ValueKey('result'),
            label: right ? '✨ Nailed it!' : 'Nice try!',
            icon: right ? Icons.check_circle_rounded : Icons.favorite_rounded,
            fill: _feedbackFill(palette, right),
          )
        : PlayPill(
            key: const ValueKey('prompt'),
            label: authoredByMe
                ? 'Waiting on $partnerName'
                : 'From $partnerName',
            icon: authoredByMe ? Icons.lock_clock_rounded : Icons.quiz_rounded,
          );

    return PastelCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    liveRegion: true,
                    child: PlayReveal(child: badge),
                  ),
                ),
              ),
              if (onDelete != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Delete trivia',
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: Row(
              children: List.generate(
                16,
                (_) => Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    color: palette.cardBorder,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(item.questionText, style: text.titleLarge),
          const SizedBox(height: 14),
          for (var i = 0; i < item.options.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _TriviaOptionTile(
              letter: i < _letters.length ? _letters[i] : '${i + 1}',
              label: item.options[i],
              isCorrectOption:
                  (item.isAnswered || authoredByMe) && i == item.correctIndex,
              isGuessedOption: item.isAnswered && i == item.guessedIndex,
              showResult: item.isAnswered,
              showAuthorHint: !item.isAnswered && authoredByMe,
              onTap: canAnswer && !submitting ? () => onGuess(i) : null,
            ),
          ],
          if (item.isAnswered) ...[
            const SizedBox(height: 10),
            Text(
              item.guessedBy == myUserId
                  ? (item.isCorrect == true
                        ? 'You knew $partnerName’s answer right away!'
                        : 'You guessed option ${_letters[item.guessedIndex ?? 0]}, answer was ${_letters[item.correctIndex]}.')
                  : (item.isCorrect == true
                        ? '$partnerName guessed your answer right!'
                        : '$partnerName guessed option ${_letters[item.guessedIndex ?? 0]}, answer was ${_letters[item.correctIndex]}.'),
              style: text.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _TriviaOptionTile extends StatelessWidget {
  const _TriviaOptionTile({
    required this.letter,
    required this.label,
    required this.isCorrectOption,
    required this.isGuessedOption,
    required this.showResult,
    required this.showAuthorHint,
    required this.onTap,
  });

  final String letter;
  final String label;
  final bool isCorrectOption;
  final bool isGuessedOption;
  final bool showResult;
  final bool showAuthorHint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final marked = showResult && (isCorrectOption || isGuessedOption);
    final hint = showAuthorHint && isCorrectOption;
    final fill = marked
        ? _feedbackFill(palette, isCorrectOption)
        : hint
        ? palette.accentGlow
        : palette.surfaceSoft;
    final option = Container(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: palette.cardBorder),
      ),
      padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: palette.cardSurface,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(letter, style: text.titleSmall),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: text.bodyLarge?.copyWith(
                fontWeight: isCorrectOption ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          if (marked || hint) ...[
            const SizedBox(width: 10),
            Icon(
              isCorrectOption
                  ? Icons.check_circle_rounded
                  : Icons.cancel_rounded,
              semanticLabel: isCorrectOption
                  ? 'Correct answer'
                  : 'Incorrect guess',
              color: palette.textPrimary,
              size: 21,
            ),
          ],
        ],
      ),
    );
    if (showResult || showAuthorHint) return option;
    return PlayChoice(onPressed: onTap, child: option);
  }
}

class _TriviaDraft {
  const _TriviaDraft({
    required this.questionText,
    required this.options,
    required this.correctIndex,
  });

  final String questionText;
  final List<String> options;
  final int correctIndex;
}

class _CreateTriviaSheet extends StatefulWidget {
  const _CreateTriviaSheet({required this.partnerName});

  final String partnerName;

  static Future<_TriviaDraft?> show(
    BuildContext context, {
    required String partnerName,
  }) {
    return showModalBottomSheet<_TriviaDraft>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _CreateTriviaSheet(partnerName: partnerName),
    );
  }

  @override
  State<_CreateTriviaSheet> createState() => _CreateTriviaSheetState();
}

class _CreateTriviaSheetState extends State<_CreateTriviaSheet> {
  final _formKey = GlobalKey<FormState>();
  final _questionController = TextEditingController();
  final _optionControllers = List.generate(3, (_) => TextEditingController());
  int _correctIndex = 0;

  @override
  void dispose() {
    _questionController.dispose();
    for (final c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      _TriviaDraft(
        questionText: _questionController.text.trim(),
        options: _optionControllers.map((c) => c.text.trim()).toList(),
        correctIndex: _correctIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    const letters = ['A', 'B', 'C'];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 4, 24, bottomInset + 24),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Quiz My Partner', style: text.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Write a question for ${widget.partnerName}. Tap the letter beside the right answer.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _questionController,
              textInputAction: TextInputAction.next,
              maxLength: CoupleTrivia.maxQuestionLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Question',
                hintText: 'What is my go-to boba order?',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a question' : null,
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Semantics(
                      selected: _correctIndex == i,
                      label: 'Mark ${letters[i]} correct',
                      child: PlayChoice(
                        onPressed: () {
                          context.selectionFeedback();
                          setState(() => _correctIndex = i);
                        },
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _correctIndex == i
                                ? palette.primary
                                : palette.surfaceSoft,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _correctIndex == i
                                  ? palette.primaryDeep
                                  : palette.cardBorder,
                              width: 1.4,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            letters[i],
                            style: text.labelLarge?.copyWith(
                              color: _correctIndex == i
                                  ? palette.onPrimary
                                  : palette.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      textInputAction: i < 2
                          ? TextInputAction.next
                          : TextInputAction.done,
                      controller: _optionControllers[i],
                      maxLength: CoupleTrivia.maxOptionLength,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: _correctIndex == i
                            ? 'Option ${letters[i]} (Correct Answer)'
                            : 'Option ${letters[i]}',
                        counterText: '',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter option ${letters[i]}'
                          : null,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(onPressed: _submit, child: const Text('Send Trivia')),
          ],
        ),
      ),
    );
  }
}
