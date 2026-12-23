import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_duo.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../domain/play_models.dart';
import 'play_controls.dart';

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
    required this.onCreatePresetRound,
    required this.onCreateCustomRound,
    required this.onSubmitVote,
    required this.onDeleteRound,
  });

  final List<LikelyRound> rounds;
  final String? myUserId;
  final String? partnerUserId;
  final String myName;
  final String partnerName;
  final String myAvatarEmoji;
  final String partnerAvatarEmoji;
  final Future<void> Function() onCreatePresetRound;
  final Future<void> Function(String customPrompt) onCreateCustomRound;
  final Future<void> Function(String roundId, String pickedUserId) onSubmitVote;
  final Future<void> Function(String roundId) onDeleteRound;

  @override
  State<MostLikelyView> createState() => _MostLikelyViewState();
}

class _MostLikelyViewState extends State<MostLikelyView> {
  bool _creating = false;
  final Set<String> _votingRoundIds = <String>{};

  Future<void> _handlePresetRound() async {
    if (_creating) return;
    HapticFeedback.mediumImpact();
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

  Future<void> _handleVote(String roundId, String pickedUserId) async {
    if (_votingRoundIds.contains(roundId)) return;
    HapticFeedback.selectionClick();
    setState(() => _votingRoundIds.add(roundId));
    try {
      await widget.onSubmitVote(roundId, pickedUserId);
    } finally {
      if (mounted) {
        setState(() => _votingRoundIds.remove(roundId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final summary = LikelyAgreementSummary.fromRounds(widget.rounds);

    return SliverList.list(
      children: [
        PastelCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Who’s More Likely To?', style: text.titleLarge),
              const SizedBox(height: 4),
              Text(
                summary.revealedCount > 0
                    ? 'Agreed on ${summary.agreedCount} of ${summary.revealedCount} rounds (${summary.agreementPercent}%)'
                    : 'Pick in secret. Both votes open together!',
                style: text.bodySmall,
              ),
              const SizedBox(height: 14),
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
                    onPressed: _creating ? null : _handlePresetRound,
                    icon: Icon(
                      _creating
                          ? Icons.hourglass_top_rounded
                          : Icons.auto_awesome_rounded,
                      size: 18,
                    ),
                    label: const Text('New Round'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                    onPressed: _creating ? null : _openCustomPromptSheet,
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Custom'),
                  ),
                ],
              ),
            ],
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
        else
          for (var i = 0; i < widget.rounds.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            _LikelyRoundCard(
              key: ValueKey(widget.rounds[i].id),
              round: widget.rounds[i],
              myUserId: widget.myUserId,
              partnerUserId: widget.partnerUserId,
              myName: widget.myName,
              partnerName: widget.partnerName,
              myAvatarEmoji: widget.myAvatarEmoji,
              partnerAvatarEmoji: widget.partnerAvatarEmoji,
              submitting: _votingRoundIds.contains(widget.rounds[i].id),
              onVote: (pickedUserId) =>
                  _handleVote(widget.rounds[i].id, pickedUserId),
              onDelete: () => widget.onDeleteRound(widget.rounds[i].id),
            ),
          ],
      ],
    );
  }
}

class _LikelyRoundCard extends StatelessWidget {
  const _LikelyRoundCard({
    super.key,
    required this.round,
    required this.myUserId,
    required this.partnerUserId,
    required this.myName,
    required this.partnerName,
    required this.myAvatarEmoji,
    required this.partnerAvatarEmoji,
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
  final bool submitting;
  final ValueChanged<String> onVote;
  final VoidCallback onDelete;

  String _nameForUserId(String userId) {
    if (userId == myUserId) return myName;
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
      padding: const EdgeInsets.all(20),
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
                      ? Icons.casino_rounded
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
              LikelyRoundState.unvoted => Row(
                children: [
                  Expanded(
                    child: _VoteChoiceButton(
                      emoji: myAvatarEmoji,
                      label: 'Me',
                      fill: palette.surfaceSoft,
                      enabled: !submitting && myUserId != null,
                      onTap: () {
                        if (myUserId != null) onVote(myUserId!);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _VoteChoiceButton(
                      emoji: partnerAvatarEmoji,
                      label: partnerName,
                      fill: palette.accentGlow,
                      enabled: !submitting && partnerUserId != null,
                      onTap: () {
                        if (partnerUserId != null) onVote(partnerUserId!);
                      },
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
                            myVote != null
                                ? 'You picked ${_nameForUserId(myVote.pickedUserId)}'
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
    final me = vote?.pickedUserId == myUserId;
    return Column(
      children: [
        Text(title, style: text.bodySmall, textAlign: TextAlign.center),
        const SizedBox(height: 6),
        _AvatarTile(
          emoji: vote == null
              ? '…'
              : me
              ? myAvatarEmoji
              : partnerAvatarEmoji,
          label: vote == null ? '—' : _nameForUserId(vote.pickedUserId),
          fill: me ? p.surfaceSoft : p.accentGlow,
        ),
      ],
    );
  }
}

class _VoteChoiceButton extends StatelessWidget {
  const _VoteChoiceButton({
    required this.emoji,
    required this.label,
    required this.fill,
    required this.enabled,
    required this.onTap,
  });
  final String emoji;
  final String label;
  final Color fill;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PlayChoice(
      onPressed: enabled ? onTap : null,
      child: _AvatarTile(emoji: emoji, label: label, fill: fill),
    );
  }
}

class _AvatarTile extends StatelessWidget {
  const _AvatarTile({
    required this.emoji,
    required this.label,
    required this.fill,
  });
  final String emoji;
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
          ExcludeSemantics(
            child: Container(
              width: 54,
              height: 54,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.cardSurface,
                shape: BoxShape.circle,
              ),
              child: Text(
                emoji,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(fontSize: 32, height: 1.2),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: p.textPrimary),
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
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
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
