import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../home/domain/dashboard_models.dart';
import '../../domain/decide_models.dart';

class DecideMatchesView extends StatelessWidget {
  const DecideMatchesView({
    super.key,
    required this.entries,
    required this.onToggleCompleted,
    required this.onRemoveMatch,
    required this.onSpinWheel,
    required this.onStartSwiping,
  });

  final List<DecideMatchEntry> entries;
  final Future<void> Function(DecideMatch match) onToggleCompleted;
  final Future<void> Function(DecideMatch match) onRemoveMatch;
  final VoidCallback onSpinWheel;
  final VoidCallback onStartSwiping;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    if (entries.isEmpty) {
      return PastelCard(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.surfaceSoft,
              ),
              child: const Text('💕', style: TextStyle(fontSize: 32)),
            ),
            const SizedBox(height: 16),
            Text(
              'No matches yet',
              textAlign: TextAlign.center,
              style: text.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'When you and your partner both swipe right on the same idea, it lands right here!',
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onStartSwiping,
              icon: const Icon(Icons.favorite_rounded, size: 18),
              label: const Text('Start Swiping'),
            ),
          ],
        ),
      );
    }

    final active = entries.where((e) => !e.isCompleted).toList();
    final completed = entries.where((e) => e.isCompleted).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (active.length >= 2) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.surfaceSoft,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: palette.cardBorder, width: 1.2),
            ),
            child: Row(
              children: [
                const Text('🎡', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Can’t pick one?', style: text.titleMedium),
                      Text(
                        'Spin the tiebreaker wheel across ${active.length} active matches.',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: onSpinWheel,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  child: const Text('Spin'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (active.isNotEmpty) ...[
          Text(
            'Ready to Enjoy (${active.length})',
            style: text.titleMedium,
          ),
          const SizedBox(height: 10),
          for (final entry in active) ...[
            _MatchRowCard(
              key: ValueKey(entry.id),
              entry: entry,
              onToggleCompleted: () {
                HapticFeedback.selectionClick();
                onToggleCompleted(entry.match);
              },
              onRemove: () => onRemoveMatch(entry.match),
            ),
            const SizedBox(height: 10),
          ],
        ],
        if (completed.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Done Together (${completed.length})',
            style: text.titleMedium?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          for (final entry in completed) ...[
            _MatchRowCard(
              key: ValueKey(entry.id),
              entry: entry,
              onToggleCompleted: () {
                HapticFeedback.selectionClick();
                onToggleCompleted(entry.match);
              },
              onRemove: () => onRemoveMatch(entry.match),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _MatchRowCard extends StatelessWidget {
  const _MatchRowCard({
    super.key,
    required this.entry,
    required this.onToggleCompleted,
    required this.onRemove,
  });

  final DecideMatchEntry entry;
  final VoidCallback onToggleCompleted;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final card = entry.card;
    final done = entry.isCompleted;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: done
            ? palette.surfaceSoft.withValues(alpha: 0.45)
            : palette.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.cardBorder, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.surfaceSoft,
            ),
            child: Text(card.emoji, style: const TextStyle(fontSize: 24)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  card.title,
                  style: text.titleMedium?.copyWith(
                    color: done ? palette.textSecondary : palette.textPrimary,
                    decoration:
                        done ? TextDecoration.lineThrough : TextDecoration.none,
                  ),
                ),
                if (card.hasSubtitle) ...[
                  const SizedBox(height: 2),
                  Text(
                    card.subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        card.category.filterLabel,
                        style: text.labelSmall?.copyWith(
                          color: palette.emphasis,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (card.hasVibeTag)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accentGlow.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          card.vibeTag!,
                          style: text.labelSmall?.copyWith(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Text(
                      'Matched ${formatRelativeTime(entry.match.matchedAt)}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              OutlinedButton(
                onPressed: onToggleCompleted,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                ),
                child: Text(done ? 'Reopen' : 'Done'),
              ),
              IconButton(
                tooltip: 'Remove match',
                onPressed: onRemove,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
