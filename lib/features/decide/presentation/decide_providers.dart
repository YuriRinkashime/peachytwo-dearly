import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../data/decide_repository.dart';
import '../domain/decide_models.dart';

/// Current user ID resolved from couple session or auth state so both live
/// sessions and isolated widget tests work consistently.
final decideCurrentUserIdProvider = Provider<String?>((ref) {
  final session = ref.watch(coupleSessionProvider).asData?.value;
  return session?.profile?.id ?? ref.watch(currentUserProvider)?.id;
});

// -----------------------------------------------------------------------------
// 1. Category Filter & Undo History State
// -----------------------------------------------------------------------------

class DecideCategoryFilterNotifier extends Notifier<DecideCategory?> {
  @override
  DecideCategory? build() => null;

  void select(DecideCategory? category) {
    if (state != category) {
      state = category;
    }
  }
}

final decideCategoryFilterProvider =
    NotifierProvider<DecideCategoryFilterNotifier, DecideCategory?>(
      DecideCategoryFilterNotifier.new,
    );

class DecideUndoStackNotifier extends Notifier<List<DecideUndoRecord>> {
  @override
  List<DecideUndoRecord> build() => const [];

  void push(DecideUndoRecord record) {
    final next = [
      for (final existing in state)
        if (existing.card.id != record.card.id) existing,
      record,
    ];
    // Cap stack depth to keep memory light on budget Android devices.
    state = next.length > 25 ? next.sublist(next.length - 25) : next;
  }

  DecideUndoRecord? pop() {
    if (state.isEmpty) return null;
    final last = state.last;
    state = state.sublist(0, state.length - 1);
    return last;
  }

  void removeByCardId(String cardId) {
    state = state.where((r) => r.card.id != cardId).toList();
  }

  void clear() {
    state = const [];
  }
}

final decideUndoStackProvider =
    NotifierProvider<DecideUndoStackNotifier, List<DecideUndoRecord>>(
      DecideUndoStackNotifier.new,
    );

/// Emits the most recent newly detected match (either from our own right swipe
/// or pushed via Realtime when our partner swipes right) so the UI can show
/// a celebratory banner.
class LatestDecideMatchNotifier extends Notifier<DecideMatch?> {
  @override
  DecideMatch? build() => null;

  void notifyMatch(DecideMatch match) {
    state = match;
  }

  void clear() {
    state = null;
  }
}

final latestDecideMatchProvider =
    NotifierProvider<LatestDecideMatchNotifier, DecideMatch?>(
      LatestDecideMatchNotifier.new,
    );

// -----------------------------------------------------------------------------
// 2. Decide Cards Provider (Auto-Seeds Starter Pack on First Visit)
// -----------------------------------------------------------------------------

class DecideCardsController extends AsyncNotifier<List<DecideCard>> {
  final Set<String> _seededCouples = <String>{};

  @override
  Future<List<DecideCard>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(decideRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToCards(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    var cards = await repo.fetchCards(coupleId);
    if (cards.isEmpty && !_seededCouples.contains(coupleId)) {
      _seededCouples.add(coupleId);
      final inserted = await repo.seedStarterPack();
      if (inserted > 0) {
        cards = await repo.fetchCards(coupleId);
      }
    }
    return cards;
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <DecideCard>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId == null) {
        unawaited(refresh());
        return;
      }
      state = AsyncData(current.where((c) => c.id != oldId).toList());
      return;
    }

    if (payload.newRecord.isNotEmpty) {
      final updated = DecideCard.fromJson(payload.newRecord);
      state = AsyncData(_mergeAndSort(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(decideRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchCards(coupleId));
  }

  Future<DecideCard> addCard({
    required DecideCategory category,
    required String title,
    String? subtitle,
    required String emoji,
    String? vibeTag,
  }) async {
    final userId = ref.read(decideCurrentUserIdProvider);
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(decideRepositoryProvider);
    if (userId == null || coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final created = await repo.createCard(
      coupleId: coupleId,
      createdBy: userId,
      category: category,
      title: title,
      subtitle: subtitle,
      emoji: emoji,
      vibeTag: vibeTag,
    );
    final current = state.asData?.value ?? const <DecideCard>[];
    state = AsyncData(_mergeAndSort(current, created));
    return created;
  }

  Future<void> archiveCard(String cardId, {bool archived = true}) async {
    final repo = ref.read(decideRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <DecideCard>[];
    state = AsyncData([
      for (final card in previous)
        if (card.id == cardId) card.copyWith(isArchived: archived) else card,
    ]);
    try {
      final updated = await repo.setCardArchived(
        cardId: cardId,
        isArchived: archived,
      );
      final latest = state.asData?.value ?? previous;
      state = AsyncData(_mergeAndSort(latest, updated));
      if (archived) {
        ref.read(decideUndoStackProvider.notifier).removeByCardId(cardId);
      }
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> deleteCard(String cardId) async {
    final repo = ref.read(decideRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <DecideCard>[];
    state = AsyncData(previous.where((c) => c.id != cardId).toList());
    try {
      await repo.deleteCard(cardId);
      ref.read(decideUndoStackProvider.notifier).removeByCardId(cardId);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<DecideCard> _mergeAndSort(List<DecideCard> list, DecideCard item) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next;
  }
}

final decideCardsProvider =
    AsyncNotifierProvider<DecideCardsController, List<DecideCard>>(
      DecideCardsController.new,
    );

// -----------------------------------------------------------------------------
// 3. Decide Swipes Provider (Optimistic Swipes, Undo, Reset Passed)
// -----------------------------------------------------------------------------

class DecideSwipesController extends AsyncNotifier<List<DecideSwipe>> {
  @override
  Future<List<DecideSwipe>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(decideRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToSwipes(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchSwipes(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    unawaited(ref.read(decidePartnerSwipedIdsProvider.notifier).refresh());
    final current = state.asData?.value ?? const <DecideSwipe>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      final oldCardId = payload.oldRecord['card_id'] as String?;
      final oldUserId = payload.oldRecord['user_id'] as String?;
      if (oldId != null) {
        state = AsyncData(current.where((s) => s.id != oldId).toList());
        return;
      }
      if (oldCardId != null && oldUserId != null) {
        state = AsyncData(
          current
              .where((s) => !(s.cardId == oldCardId && s.userId == oldUserId))
              .toList(),
        );
        return;
      }
      unawaited(refresh());
      return;
    }

    if (payload.newRecord.isNotEmpty) {
      final updated = DecideSwipe.fromJson(payload.newRecord);
      state = AsyncData(_upsertSwipe(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(decideRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchSwipes(coupleId));
  }

  Future<DecideSwipeResult> swipeCard({
    required DecideCard card,
    required bool liked,
  }) async {
    final userId = ref.read(decideCurrentUserIdProvider);
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(decideRepositoryProvider);
    if (userId == null || coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final previous = state.asData?.value ?? const <DecideSwipe>[];
    final optimistic = DecideSwipe(
      id: 'local-${card.id}-$userId',
      coupleId: coupleId,
      cardId: card.id,
      userId: userId,
      liked: liked,
      swipedAt: DateTime.now().toUtc(),
    );
    state = AsyncData(_upsertSwipe(previous, optimistic));

    try {
      final result = await repo.recordSwipe(cardId: card.id, liked: liked);
      ref
          .read(decideUndoStackProvider.notifier)
          .push(
            DecideUndoRecord(
              card: card,
              liked: liked,
              createdMatchId: result.matched ? result.matchId : null,
            ),
          );

      if (result.matched && result.matchId != null) {
        final match = DecideMatch(
          id: result.matchId!,
          coupleId: coupleId,
          cardId: card.id,
          matchedAt: DateTime.now().toUtc(),
        );
        ref.read(decideMatchesProvider.notifier).upsertLocalMatch(match);
        ref.read(latestDecideMatchProvider.notifier).notifyMatch(match);
      }

      return result;
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<DecideCard?> undoLastSwipe() async {
    final userId = ref.read(decideCurrentUserIdProvider);
    final repo = ref.read(decideRepositoryProvider);
    if (userId == null || repo == null) return null;

    final record = ref.read(decideUndoStackProvider.notifier).pop();
    if (record == null) return null;

    final previous = state.asData?.value ?? const <DecideSwipe>[];
    state = AsyncData(
      previous
          .where((s) => !(s.cardId == record.card.id && s.userId == userId))
          .toList(),
    );

    try {
      await repo.deleteOwnSwipe(cardId: record.card.id, userId: userId);
      if (record.createdMatchId != null) {
        await ref
            .read(decideMatchesProvider.notifier)
            .removeMatch(record.createdMatchId!);
      }
      return record.card;
    } catch (_) {
      state = AsyncData(previous);
      ref.read(decideUndoStackProvider.notifier).push(record);
      rethrow;
    }
  }

  Future<int> resetPassedInCategory(DecideCategory? category) async {
    final userId = ref.read(decideCurrentUserIdProvider);
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(decideRepositoryProvider);
    if (userId == null || coupleId == null || repo == null) return 0;

    final cards = ref.read(decideCardsProvider).asData?.value ?? const [];
    final previous = state.asData?.value ?? const <DecideSwipe>[];
    final passedIds = DecideQueueFilter.passedCardIds(
      cards: cards,
      swipes: previous,
      myUserId: userId,
      categoryFilter: category,
    );
    if (passedIds.isEmpty) return 0;

    final idSet = passedIds.toSet();
    state = AsyncData(
      previous
          .where((s) => !(s.userId == userId && !s.liked && idSet.contains(s.cardId)))
          .toList(),
    );

    try {
      await repo.resetPassedSwipes(
        coupleId: coupleId,
        userId: userId,
        cardIds: passedIds,
      );
      for (final cardId in passedIds) {
        ref.read(decideUndoStackProvider.notifier).removeByCardId(cardId);
      }
      return passedIds.length;
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<DecideSwipe> _upsertSwipe(List<DecideSwipe> list, DecideSwipe item) {
    final next = [
      item,
      for (final existing in list)
        if (!(existing.cardId == item.cardId && existing.userId == item.userId))
          existing,
    ]..sort((a, b) => b.swipedAt.compareTo(a.swipedAt));
    return next;
  }
}

final decideSwipesProvider =
    AsyncNotifierProvider<DecideSwipesController, List<DecideSwipe>>(
      DecideSwipesController.new,
    );

// -----------------------------------------------------------------------------
// 4. Decide Matches Provider (Realtime Mutual Match Sync)
// -----------------------------------------------------------------------------

class DecideMatchesController extends AsyncNotifier<List<DecideMatch>> {
  @override
  Future<List<DecideMatch>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(decideRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToMatches(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchMatches(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <DecideMatch>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId == null) {
        unawaited(refresh());
        return;
      }
      state = AsyncData(current.where((m) => m.id != oldId).toList());
      return;
    }

    if (payload.newRecord.isNotEmpty) {
      final updated = DecideMatch.fromJson(payload.newRecord);
      final existed = current.any((m) => m.id == updated.id);
      state = AsyncData(_mergeAndSort(current, updated));
      if (payload.eventType == PostgresChangeEvent.insert && !existed) {
        ref.read(latestDecideMatchProvider.notifier).notifyMatch(updated);
      }
    }
  }

  void upsertLocalMatch(DecideMatch match) {
    final current = state.asData?.value ?? const <DecideMatch>[];
    state = AsyncData(_mergeAndSort(current, match));
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(decideRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchMatches(coupleId));
  }

  Future<void> toggleCompleted(DecideMatch match) async {
    final repo = ref.read(decideRepositoryProvider);
    if (repo == null) return;

    final nextDone = !match.isCompleted;
    final previous = state.asData?.value ?? const <DecideMatch>[];
    final optimistic = match.copyWith(
      isCompleted: nextDone,
      completedAt: nextDone ? DateTime.now().toUtc() : null,
      clearCompletedAt: !nextDone,
    );
    state = AsyncData(_mergeAndSort(previous, optimistic));

    try {
      final saved = await repo.setMatchCompleted(
        matchId: match.id,
        isCompleted: nextDone,
      );
      final latest = state.asData?.value ?? previous;
      state = AsyncData(_mergeAndSort(latest, saved));
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> removeMatch(String matchId) async {
    final repo = ref.read(decideRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <DecideMatch>[];
    state = AsyncData(previous.where((m) => m.id != matchId).toList());
    try {
      await repo.deleteMatch(matchId);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<DecideMatch> _mergeAndSort(List<DecideMatch> list, DecideMatch item) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) {
        if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
        return b.matchedAt.compareTo(a.matchedAt);
      });
    return next;
  }
}

final decideMatchesProvider =
    AsyncNotifierProvider<DecideMatchesController, List<DecideMatch>>(
      DecideMatchesController.new,
    );

// -----------------------------------------------------------------------------
// 5. Derived Queue & Resolved Match Providers
// -----------------------------------------------------------------------------

final decideQueueProvider = Provider<List<DecideCard>>((ref) {
  final cards = ref.watch(decideCardsProvider).asData?.value ?? const [];
  final swipes = ref.watch(decideSwipesProvider).asData?.value ?? const [];
  final myUserId = ref.watch(decideCurrentUserIdProvider);
  final categoryFilter = ref.watch(decideCategoryFilterProvider);

  return DecideQueueFilter.buildQueue(
    cards: cards,
    swipes: swipes,
    myUserId: myUserId,
    categoryFilter: categoryFilter,
  );
});

final decidePassedCountProvider = Provider<int>((ref) {
  final cards = ref.watch(decideCardsProvider).asData?.value ?? const [];
  final swipes = ref.watch(decideSwipesProvider).asData?.value ?? const [];
  final myUserId = ref.watch(decideCurrentUserIdProvider);
  final categoryFilter = ref.watch(decideCategoryFilterProvider);

  return DecideQueueFilter.passedCardIds(
    cards: cards,
    swipes: swipes,
    myUserId: myUserId,
    categoryFilter: categoryFilter,
  ).length;
});

final decideMatchEntriesProvider = Provider<List<DecideMatchEntry>>((ref) {
  final matches = ref.watch(decideMatchesProvider).asData?.value ?? const [];
  final cards = ref.watch(decideCardsProvider).asData?.value ?? const [];
  return DecideQueueFilter.resolveMatches(matches: matches, cards: cards);
});

final decideActiveMatchesProvider = Provider<List<DecideMatchEntry>>((ref) {
  final entries = ref.watch(decideMatchEntriesProvider);
  return entries.where((e) => !e.isCompleted).toList();
});

/// Lightweight set of card IDs the paired partner has already swiped on
/// (without revealing whether they liked or passed).
class DecidePartnerSwipedIdsController extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(decideRepositoryProvider);
    if (coupleId == null || repo == null) return const <String>{};
    try {
      return await repo.fetchPartnerSwipedCardIds();
    } catch (_) {
      return const <String>{};
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(decideRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchPartnerSwipedCardIds());
  }
}

final decidePartnerSwipedIdsProvider =
    AsyncNotifierProvider<DecidePartnerSwipedIdsController, Set<String>>(
      DecidePartnerSwipedIdsController.new,
    );
