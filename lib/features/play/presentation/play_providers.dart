import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../../pet/presentation/pet_providers.dart';
import '../data/play_repository.dart';
import '../domain/play_models.dart';

/// Current user ID resolved from couple session or auth state so both live
/// sessions and isolated widget tests behave identically.
final playCurrentUserIdProvider = Provider<String?>((ref) {
  final session = ref.watch(coupleSessionProvider).asData?.value;
  return session?.profile?.id ?? ref.watch(currentUserProvider)?.id;
});

// -----------------------------------------------------------------------------
// 1. Today's Daily Prompt Provider (Realtime + Anti-Peek Reveal)
// -----------------------------------------------------------------------------

class DailyPromptController extends AsyncNotifier<DailyPromptEntry?> {
  @override
  Future<DailyPromptEntry?> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return null;

    final channel = repo.subscribeToDailyQuestion(
      coupleId: coupleId,
      onEvent: (_) {
        unawaited(refresh());
        unawaited(ref.read(pastDailyPromptsProvider.notifier).refresh());
        unawaited(ref.read(coupleStreakProvider.notifier).refresh());
      },
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.getOrCreateDailyPrompt(DateTime.now());
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(
      () => repo.getOrCreateDailyPrompt(DateTime.now()),
    );
  }

  Future<DailyPromptEntry> submitAnswer(String answerText) async {
    final current = state.asData?.value;
    final repo = ref.read(playRepositoryProvider);
    if (current == null || repo == null) {
      throw StateError('Today’s question is not ready yet.');
    }

    final updated = await repo.submitDailyAnswer(
      couplePromptId: current.id,
      answerText: answerText,
    );
    state = AsyncData(updated);
    unawaited(ref.read(coupleStreakProvider.notifier).refresh());
    unawaited(ref.read(pastDailyPromptsProvider.notifier).refresh());
    unawaited(
      ref
          .read(couplePetProvider.notifier)
          .awardTreats(amount: 1, reason: 'daily_question'),
    );
    return updated;
  }
}

final dailyPromptProvider =
    AsyncNotifierProvider<DailyPromptController, DailyPromptEntry?>(
      DailyPromptController.new,
    );

// -----------------------------------------------------------------------------
// 2. Couple Streak Provider (Realtime Sync)
// -----------------------------------------------------------------------------

class CoupleStreakController extends AsyncNotifier<CoupleStreak> {
  @override
  Future<CoupleStreak> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return CoupleStreak.empty('');

    final channel = repo.subscribeToStreak(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchStreak(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    if (payload.newRecord.isNotEmpty) {
      state = AsyncData(CoupleStreak.fromJson(payload.newRecord));
      return;
    }
    unawaited(refresh());
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchStreak(coupleId));
  }
}

final coupleStreakProvider =
    AsyncNotifierProvider<CoupleStreakController, CoupleStreak>(
      CoupleStreakController.new,
    );

// -----------------------------------------------------------------------------
// 3. Past Daily Prompts Archive Provider
// -----------------------------------------------------------------------------

class PastDailyPromptsController extends AsyncNotifier<List<DailyPromptEntry>> {
  @override
  Future<List<DailyPromptEntry>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    return _fetchArchive(repo, coupleId);
  }

  Future<List<DailyPromptEntry>> _fetchArchive(
    PlayRepository repo,
    String coupleId,
  ) async {
    final all = await repo.fetchDailyPrompts(coupleId);
    final today = StreakCalculator.dateOnly(DateTime.now());
    return all
        .where((entry) => StreakCalculator.dayDifference(entry.promptDate, today) > 0)
        .toList();
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => _fetchArchive(repo, coupleId));
  }
}

final pastDailyPromptsProvider =
    AsyncNotifierProvider<PastDailyPromptsController, List<DailyPromptEntry>>(
      PastDailyPromptsController.new,
    );

// -----------------------------------------------------------------------------
// 4. "Who's More Likely To?" Provider (Realtime Sync)
// -----------------------------------------------------------------------------

class LikelyRoundsController extends AsyncNotifier<List<LikelyRound>> {
  @override
  Future<List<LikelyRound>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToLikelyGames(
      coupleId: coupleId,
      onEvent: (_) => unawaited(refresh()),
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchLikelyRounds(coupleId);
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchLikelyRounds(coupleId));
  }

  Future<LikelyRound> createRound({String? customPrompt}) async {
    final repo = ref.read(playRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final created = await repo.createLikelyRound(customPrompt: customPrompt);
    final current = state.asData?.value ?? const <LikelyRound>[];
    state = AsyncData(_mergeAndSort(current, created));
    return created;
  }

  Future<LikelyRound> submitVote({
    required String roundId,
    String? pickedUserId,
    bool isNobody = false,
  }) async {
    final repo = ref.read(playRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final updated = await repo.submitLikelyVote(
      roundId: roundId,
      pickedUserId: pickedUserId,
      isNobody: isNobody,
    );
    final current = state.asData?.value ?? const <LikelyRound>[];
    state = AsyncData(_mergeAndSort(current, updated));
    return updated;
  }

  Future<void> deleteRound(String roundId) async {
    final repo = ref.read(playRepositoryProvider);
    if (repo == null) return;

    final previous = state.asData?.value ?? const <LikelyRound>[];
    state = AsyncData(previous.where((r) => r.id != roundId).toList());
    try {
      await repo.deleteLikelyRound(roundId);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<LikelyRound> _mergeAndSort(List<LikelyRound> list, LikelyRound item) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next;
  }
}

final likelyRoundsProvider =
    AsyncNotifierProvider<LikelyRoundsController, List<LikelyRound>>(
      LikelyRoundsController.new,
    );

// -----------------------------------------------------------------------------
// 5. "Know Me Trivia" Provider (Realtime Sync + Score Summary)
// -----------------------------------------------------------------------------

class CoupleTriviaController extends AsyncNotifier<List<CoupleTrivia>> {
  @override
  Future<List<CoupleTrivia>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToTrivia(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchTrivia(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <CoupleTrivia>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId == null) {
        unawaited(refresh());
        return;
      }
      state = AsyncData(current.where((t) => t.id != oldId).toList());
      return;
    }

    if (payload.newRecord.isNotEmpty) {
      final updated = CoupleTrivia.fromJson(payload.newRecord);
      state = AsyncData(_mergeAndSort(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchTrivia(coupleId));
  }

  Future<CoupleTrivia> createQuestion({
    required String questionText,
    required List<String> options,
    required int correctIndex,
  }) async {
    final userId = ref.read(playCurrentUserIdProvider);
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (userId == null || coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final created = await repo.createTrivia(
      coupleId: coupleId,
      authorId: userId,
      questionText: questionText,
      options: options,
      correctIndex: correctIndex,
    );
    final current = state.asData?.value ?? const <CoupleTrivia>[];
    state = AsyncData(_mergeAndSort(current, created));
    return created;
  }

  Future<CoupleTrivia> submitGuess({
    required String triviaId,
    required int guessedIndex,
  }) async {
    final repo = ref.read(playRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final updated = await repo.answerTrivia(
      triviaId: triviaId,
      guessedIndex: guessedIndex,
    );
    final current = state.asData?.value ?? const <CoupleTrivia>[];
    state = AsyncData(_mergeAndSort(current, updated));
    return updated;
  }

  Future<void> deleteQuestion(String triviaId) async {
    final repo = ref.read(playRepositoryProvider);
    if (repo == null) return;

    final previous = state.asData?.value ?? const <CoupleTrivia>[];
    state = AsyncData(previous.where((t) => t.id != triviaId).toList());
    try {
      await repo.deleteTrivia(triviaId);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<CoupleTrivia> _mergeAndSort(List<CoupleTrivia> list, CoupleTrivia item) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next;
  }
}

final coupleTriviaProvider =
    AsyncNotifierProvider<CoupleTriviaController, List<CoupleTrivia>>(
      CoupleTriviaController.new,
    );

final triviaScoreProvider = Provider<TriviaScoreSummary>((ref) {
  final items = ref.watch(coupleTriviaProvider).asData?.value ?? const [];
  final myUserId = ref.watch(playCurrentUserIdProvider);
  return TriviaScoreSummary.compute(items, myUserId: myUserId);
});

// -----------------------------------------------------------------------------
// 6. "This or That" — 2-Hour Sync Drop Providers (Realtime + Anti-Peek)
// -----------------------------------------------------------------------------

class TotSessionController extends AsyncNotifier<TotSession?> {
  @override
  Future<TotSession?> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return null;

    final channel = repo.subscribeToTot(
      coupleId: coupleId,
      onEvent: (_) {
        unawaited(refresh());
        unawaited(ref.read(pastTotSessionsProvider.notifier).refresh());
      },
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.getOrCreateTotSession();
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.getOrCreateTotSession());
  }

  Future<TotSession> submitAnswers(Map<String, String> answers) async {
    final current = state.asData?.value;
    final repo = ref.read(playRepositoryProvider);
    if (current == null || repo == null) {
      throw StateError('This or That pack is not ready yet.');
    }

    final updated = await repo.submitTotAnswers(
      sessionId: current.id,
      answers: answers,
    );
    state = AsyncData(updated);
    unawaited(ref.read(pastTotSessionsProvider.notifier).refresh());
    if (updated.isRevealed) {
      unawaited(ref.read(couplePetProvider.notifier).refresh());
    }
    return updated;
  }
}

final totSessionProvider =
    AsyncNotifierProvider<TotSessionController, TotSession?>(
      TotSessionController.new,
    );

class PastTotSessionsController extends AsyncNotifier<List<TotSession>> {
  @override
  Future<List<TotSession>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return const [];
    return _fetchArchive(repo, coupleId);
  }

  Future<List<TotSession>> _fetchArchive(
    PlayRepository repo,
    String coupleId,
  ) async {
    final all = await repo.fetchTotSessions(coupleId);
    final currentSlot = PlayDropWindow.slotKeyFor(DateTime.now());
    return all.where((s) => s.slotKey != currentSlot).toList();
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => _fetchArchive(repo, coupleId));
  }
}

final pastTotSessionsProvider =
    AsyncNotifierProvider<PastTotSessionsController, List<TotSession>>(
      PastTotSessionsController.new,
    );

// -----------------------------------------------------------------------------
// 7. "Finish My Sentence" — 2-Hour Co-op Drop Providers (Realtime + Anti-Peek)
// -----------------------------------------------------------------------------

class SentenceRoundController extends AsyncNotifier<SentenceRound?> {
  @override
  Future<SentenceRound?> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return null;

    final channel = repo.subscribeToSentenceRounds(
      coupleId: coupleId,
      onEvent: (_) {
        unawaited(refresh());
        unawaited(ref.read(pastSentenceRoundsProvider.notifier).refresh());
      },
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.getOrCreateSentenceRound();
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.getOrCreateSentenceRound());
  }

  Future<SentenceRound> submitAnswer(String answerText) async {
    final current = state.asData?.value;
    final repo = ref.read(playRepositoryProvider);
    if (current == null || repo == null) {
      throw StateError('Finish My Sentence round is not ready yet.');
    }

    final updated = await repo.submitSentenceAnswer(
      roundId: current.id,
      answerText: answerText,
    );
    state = AsyncData(updated);
    unawaited(ref.read(pastSentenceRoundsProvider.notifier).refresh());
    if (updated.isRevealed) {
      unawaited(ref.read(couplePetProvider.notifier).refresh());
    }
    return updated;
  }
}

final sentenceRoundProvider =
    AsyncNotifierProvider<SentenceRoundController, SentenceRound?>(
      SentenceRoundController.new,
    );

class PastSentenceRoundsController extends AsyncNotifier<List<SentenceRound>> {
  @override
  Future<List<SentenceRound>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(playRepositoryProvider);
    if (coupleId == null || repo == null) return const [];
    return _fetchArchive(repo, coupleId);
  }

  Future<List<SentenceRound>> _fetchArchive(
    PlayRepository repo,
    String coupleId,
  ) async {
    final all = await repo.fetchSentenceRounds(coupleId);
    final currentSlot = PlayDropWindow.slotKeyFor(DateTime.now());
    return all.where((r) => r.slotKey != currentSlot).toList();
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(playRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => _fetchArchive(repo, coupleId));
  }
}

final pastSentenceRoundsProvider =
    AsyncNotifierProvider<PastSentenceRoundsController, List<SentenceRound>>(
      PastSentenceRoundsController.new,
    );
