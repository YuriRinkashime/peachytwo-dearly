import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/preferences/device_preferences_provider.dart';
import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/pastel_card.dart';
import '../onboarding/presentation/couple_state_provider.dart';
import 'domain/decide_models.dart';
import 'presentation/decide_providers.dart';
import 'presentation/widgets/add_idea_sheet.dart';
import 'presentation/widgets/decide_matches_view.dart';
import 'presentation/widgets/decide_swipe_deck.dart';
import 'presentation/widgets/match_celebration_sheet.dart';
import 'presentation/widgets/quick_spin_modal.dart';
import 'presentation/widgets/tiebreaker_wheel_modal.dart';

class DecideScreen extends ConsumerStatefulWidget {
  const DecideScreen({super.key});

  @override
  ConsumerState<DecideScreen> createState() => _DecideScreenState();
}

class _DecideScreenState extends ConsumerState<DecideScreen> {
  int _activeTab = 0; // 0 = Swipe, 1 = Matches
  String? _celebratingMatchId;

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(decideCardsProvider.notifier).refresh(),
      ref.read(decideSwipesProvider.notifier).refresh(),
      ref.read(decideMatchesProvider.notifier).refresh(),
      ref.read(decidePartnerSwipedIdsProvider.notifier).refresh(),
    ]);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showMatchCelebration({
    required DecideCard card,
    required String partnerName,
  }) async {
    if (!mounted) return;
    final action = await MatchCelebrationSheet.show(
      context,
      card: card,
      partnerName: partnerName,
    );
    if (!mounted) return;
    ref.read(latestDecideMatchProvider.notifier).clear();
    _celebratingMatchId = null;
    if (action == MatchCelebrationAction.letsDoIt) {
      setState(() => _activeTab = 1);
    }
  }

  Future<void> _openAddIdeaSheet() async {
    final category = ref.read(decideCategoryFilterProvider);
    final added = await AddIdeaSheet.show(
      context,
      initialCategory: category,
      onSubmit:
          ({
            required category,
            required title,
            subtitle,
            required emoji,
            vibeTag,
          }) async {
            await ref
                .read(decideCardsProvider.notifier)
                .addCard(
                  category: category,
                  title: title,
                  subtitle: subtitle,
                  emoji: emoji,
                  vibeTag: vibeTag,
                );
          },
    );
    if (added == true) {
      _showSnack('Added to your shared deck ✨');
    }
  }

  Future<void> _openQuickSpinWheel() async {
    HapticFeedback.selectionClick();
    final winner = await QuickSpinWheelModal.show(context);
    if (winner != null && mounted) {
      _showSnack('Quick Spin picked: $winner 🎯');
    }
  }

  Future<void> _openTiebreakerWheel(
    List<DecideMatchEntry> activeMatches,
  ) async {
    if (activeMatches.length < 2) return;
    final chosen = await TiebreakerWheelModal.show(
      context,
      activeMatches: activeMatches,
    );
    if (chosen != null) {
      _showSnack('It’s settled: ${chosen.card.emoji} ${chosen.card.title}!');
    }
  }

  Future<void> _handleSwipe(DecideCard card, bool liked) async {
    try {
      await ref
          .read(decideSwipesProvider.notifier)
          .swipeCard(card: card, liked: liked);
    } catch (_) {
      _showSnack('Couldn’t save swipe right now. Try again!');
    }
  }

  Future<void> _handleUndo() async {
    try {
      final restored = await ref
          .read(decideSwipesProvider.notifier)
          .undoLastSwipe();
      if (restored != null) {
        _showSnack('Brought back “${restored.title}”');
      }
    } catch (_) {
      _showSnack('Couldn’t undo last swipe right now.');
    }
  }

  Future<void> _handleResetPassed() async {
    final category = ref.read(decideCategoryFilterProvider);
    try {
      final count = await ref
          .read(decideSwipesProvider.notifier)
          .resetPassedInCategory(category);
      if (count > 0) {
        _showSnack(
          'Brought back $count passed ${count == 1 ? 'idea' : 'ideas'}!',
        );
      }
    } catch (_) {
      _showSnack('Couldn’t reset passed ideas right now.');
    }
  }

  Future<void> _handleArchiveCard(DecideCard card) async {
    try {
      await ref.read(decideCardsProvider.notifier).archiveCard(card.id);
      _showSnack('Archived “${card.title}”');
    } catch (_) {
      _showSnack('Couldn’t archive that idea right now.');
    }
  }

  Future<void> _handleDeleteCard(DecideCard card) async {
    try {
      await ref.read(decideCardsProvider.notifier).deleteCard(card.id);
      _showSnack('Deleted “${card.title}”');
    } catch (_) {
      _showSnack('Couldn’t delete that idea right now.');
    }
  }

  Future<void> _handleToggleMatchDone(DecideMatch match) async {
    try {
      await ref.read(decideMatchesProvider.notifier).toggleCompleted(match);
    } catch (_) {
      _showSnack('Couldn’t update match status right now.');
    }
  }

  Future<void> _handleRemoveMatch(DecideMatch match) async {
    try {
      await ref.read(decideMatchesProvider.notifier).removeMatch(match.id);
    } catch (_) {
      _showSnack('Couldn’t remove match right now.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final session = ref.watch(coupleSessionProvider).asData?.value;
    final partnerName = (session?.partnerProfile?.nickname?.isNotEmpty ?? false)
        ? session!.partnerProfile!.nickname!
        : 'your partner';
    final myUserId = ref.watch(decideCurrentUserIdProvider);

    final cardsAsync = ref.watch(decideCardsProvider);
    final selectedCategory = ref.watch(decideCategoryFilterProvider);
    final queue = ref.watch(decideQueueProvider);
    final passedCount = ref.watch(decidePassedCountProvider);
    final undoStack = ref.watch(decideUndoStackProvider);
    final matchEntries = ref.watch(decideMatchEntriesProvider);
    final activeMatches = ref.watch(decideActiveMatchesProvider);
    final partnerSwipedIds =
        ref.watch(decidePartnerSwipedIdsProvider).asData?.value ??
        const <String>{};
    final dismissedExplainer = ref.watch(
      devicePreferencesProvider.select((p) => p.dismissedDecideExplainer),
    );

    // Pop the one-shot Bunny & Bear celebration sheet when both partners match.
    ref.listen<DecideMatch?>(latestDecideMatchProvider, (previous, next) {
      if (next == null || next.id == _celebratingMatchId) return;
      final cards = ref.read(decideCardsProvider).asData?.value ?? const [];
      DecideCard? matchedCard;
      for (final card in cards) {
        if (card.id == next.cardId) {
          matchedCard = card;
          break;
        }
      }
      if (matchedCard == null) return;
      _celebratingMatchId = next.id;
      final cardToCelebrate = matchedCard;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          _showMatchCelebration(
            card: cardToCelebrate,
            partnerName: partnerName,
          ),
        );
      });
    });

    return DearlyBackground(
      ambient: true,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: palette.primaryDeep,
          backgroundColor: palette.cardSurface,
          onRefresh: _refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 116),
            children: [
              // Header
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Decide Together', style: text.headlineSmall),
                            const SizedBox(height: 2),
                            Text(
                              'Swipe food, movies & dates with $partnerName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (activeMatches.length < 2) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _openQuickSpinWheel,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          icon: const Icon(Icons.bolt_rounded, size: 18),
                          label: const Text('Quick Spin'),
                        ),
                      ],
                    ],
                  ),
                  if (activeMatches.length >= 2) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _openQuickSpinWheel,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.bolt_rounded, size: 18),
                          label: const Text('Quick Spin'),
                        ),
                        FilledButton.icon(
                          onPressed: () => _openTiebreakerWheel(activeMatches),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.casino_rounded, size: 18),
                          label: const Text('Spin Wheel'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              if (!dismissedExplainer) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 3, 4, 3),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: palette.cardBorder, width: 1.1),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.tips_and_updates_outlined,
                        size: 15,
                        color: palette.emphasis,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Swipe privately. Two yeses make a match!',
                            maxLines: 1,
                            style: text.bodySmall?.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Dismiss tip',
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: palette.textSecondary,
                        ),
                        onPressed: () => ref
                            .read(devicePreferencesProvider.notifier)
                            .setDismissedDecideExplainer(true),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),

              // Top switcher: Swipe vs Matches (with count badge)
              _DecideModeSwitcher(
                selectedIndex: _activeTab,
                activeMatchCount: activeMatches.length,
                onChanged: (index) {
                  HapticFeedback.selectionClick();
                  setState(() => _activeTab = index);
                },
              ),
              const SizedBox(height: 12),

              // Main content
              if (cardsAsync.isLoading && !cardsAsync.hasValue)
                PastelCard(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: palette.primary),
                      const SizedBox(height: 14),
                      Text(
                        'Preparing your idea deck…',
                        style: text.titleMedium,
                      ),
                    ],
                  ),
                )
              else if (cardsAsync.hasError && !cardsAsync.hasValue)
                PastelCard(
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 36,
                        color: palette.primaryDeep,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Couldn’t load your Decide deck',
                        style: text.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: _refreshAll,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (_activeTab == 0)
                DecideSwipeDeck(
                  queue: queue,
                  selectedCategory: selectedCategory,
                  passedCount: passedCount,
                  canUndo: undoStack.isNotEmpty,
                  myUserId: myUserId,
                  partnerName: partnerName,
                  partnerSwipedCardIds: partnerSwipedIds,
                  onSelectCategory: (cat) => ref
                      .read(decideCategoryFilterProvider.notifier)
                      .select(cat),
                  onSwipe: _handleSwipe,
                  onUndo: _handleUndo,
                  onAddIdea: _openAddIdeaSheet,
                  onResetPassed: _handleResetPassed,
                  onArchiveCard: _handleArchiveCard,
                  onDeleteCard: _handleDeleteCard,
                )
              else
                DecideMatchesView(
                  entries: matchEntries,
                  onToggleCompleted: _handleToggleMatchDone,
                  onRemoveMatch: _handleRemoveMatch,
                  onSpinWheel: () => _openTiebreakerWheel(activeMatches),
                  onStartSwiping: () => setState(() => _activeTab = 0),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DecideModeSwitcher extends StatelessWidget {
  const _DecideModeSwitcher({
    required this.selectedIndex,
    required this.activeMatchCount,
    required this.onChanged,
  });

  final int selectedIndex;
  final int activeMatchCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final duration = context.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: BorderSide(color: palette.cardBorder, width: 1.2),
        ),
        color: palette.surfaceSoft,
      ),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                alignment: selectedIndex == 0
                    ? AlignmentDirectional.centerStart
                    : AlignmentDirectional.centerEnd,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      color: palette.cardSurface,
                    ),
                  ),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: selectedIndex == 0,
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => onChanged(0),
                        child: SizedBox(
                          height: 48,
                          child: Center(
                            child: Text(
                              'Swipe',
                              style: text.labelLarge?.copyWith(
                                color: selectedIndex == 0
                                    ? palette.emphasis
                                    : palette.textSecondary,
                                fontWeight: selectedIndex == 0
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: selectedIndex == 1,
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => onChanged(1),
                        child: SizedBox(
                          height: 48,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Matches',
                                style: text.labelLarge?.copyWith(
                                  color: selectedIndex == 1
                                      ? palette.emphasis
                                      : palette.textSecondary,
                                  fontWeight: selectedIndex == 1
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                              if (activeMatchCount > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.primary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$activeMatchCount',
                                    style: text.labelSmall?.copyWith(
                                      color: palette.onPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
