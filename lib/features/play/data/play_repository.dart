import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../onboarding/domain/couple_models.dart';
import '../domain/play_models.dart';

class PlayRepository {
  PlayRepository(this._client);

  final SupabaseClient _client;

  static const String _dailyPromptSelect =
      '*, daily_prompt_bank(*), daily_question_answers(*)';

  static const String _sentenceRoundSelect =
      '*, sentence_prompt_bank(*), couple_sentence_answers(*)';

  // ---------------------------------------------------------------------------
  // 1. Daily Question & Streaks
  // ---------------------------------------------------------------------------

  Future<DailyPromptEntry> getOrCreateDailyPrompt(DateTime localDate) async {
    final raw = await _client.rpc(
      'get_or_create_daily_prompt',
      params: {'p_local_date': formatSqlDate(localDate)},
    );
    final promptRow = Map<String, dynamic>.from(raw as Map);
    final promptRowId = promptRow['id'] as String;
    return fetchDailyPromptById(promptRowId);
  }

  Future<DailyPromptEntry> fetchDailyPromptById(String couplePromptId) async {
    final row = await _client
        .from('couple_daily_prompts')
        .select(_dailyPromptSelect)
        .eq('id', couplePromptId)
        .single();
    return DailyPromptEntry.fromJson(row);
  }

  Future<List<DailyPromptEntry>> fetchDailyPrompts(
    String coupleId, {
    int limit = 30,
  }) async {
    final rows = await _client
        .from('couple_daily_prompts')
        .select(_dailyPromptSelect)
        .eq('couple_id', coupleId)
        .order('prompt_date', ascending: false)
        .limit(limit);
    return rows.map(DailyPromptEntry.fromJson).toList();
  }

  Future<DailyPromptEntry> submitDailyAnswer({
    required String couplePromptId,
    required String answerText,
  }) async {
    await _client.rpc(
      'submit_daily_answer',
      params: {
        'p_couple_prompt_id': couplePromptId,
        'p_answer_text': answerText.trim(),
      },
    );
    return fetchDailyPromptById(couplePromptId);
  }

  Future<CoupleStreak> fetchStreak(String coupleId) async {
    final row = await _client
        .from('couple_streaks')
        .select()
        .eq('couple_id', coupleId)
        .maybeSingle();
    if (row == null) return CoupleStreak.empty(coupleId);
    return CoupleStreak.fromJson(row);
  }

  RealtimeChannel subscribeToDailyQuestion({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('play-daily-$coupleId');
    final filter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'couple_id',
      value: coupleId,
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_daily_prompts',
          filter: filter,
          callback: onEvent,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'daily_question_answers',
          filter: filter,
          callback: onEvent,
        )
        .subscribe();
    return channel;
  }

  RealtimeChannel subscribeToStreak({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('play-streak-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_streaks',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'couple_id',
            value: coupleId,
          ),
          callback: onEvent,
        )
        .subscribe();
    return channel;
  }

  // ---------------------------------------------------------------------------
  // 2. "Who's More Likely To?"
  // ---------------------------------------------------------------------------

  Future<List<LikelyRound>> fetchLikelyRounds(
    String coupleId, {
    int limit = 30,
  }) async {
    final rows = await _client
        .from('likely_rounds')
        .select('*, likely_votes(*)')
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(LikelyRound.fromJson).toList();
  }

  Future<LikelyRound> fetchLikelyRoundById(String roundId) async {
    final row = await _client
        .from('likely_rounds')
        .select('*, likely_votes(*)')
        .eq('id', roundId)
        .single();
    return LikelyRound.fromJson(row);
  }

  Future<LikelyRound> createLikelyRound({String? customPrompt}) async {
    final clean = customPrompt?.trim();
    final raw = await _client.rpc(
      'create_likely_round',
      params: {
        'p_prompt_text': (clean == null || clean.isEmpty) ? null : clean,
      },
    );
    return LikelyRound.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  Future<LikelyRound> submitLikelyVote({
    required String roundId,
    String? pickedUserId,
    bool isNobody = false,
  }) async {
    await _client.rpc(
      'submit_likely_vote',
      params: {
        'p_round_id': roundId,
        'p_picked_user_id': isNobody ? null : pickedUserId,
        'p_is_nobody': isNobody,
      },
    );
    return fetchLikelyRoundById(roundId);
  }

  Future<void> deleteLikelyRound(String roundId) async {
    await _client.from('likely_rounds').delete().eq('id', roundId);
  }

  RealtimeChannel subscribeToLikelyGames({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('play-likely-$coupleId');
    final filter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'couple_id',
      value: coupleId,
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'likely_rounds',
          filter: filter,
          callback: onEvent,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'likely_votes',
          filter: filter,
          callback: onEvent,
        )
        .subscribe();
    return channel;
  }

  // ---------------------------------------------------------------------------
  // 3. "Know Me Trivia"
  // ---------------------------------------------------------------------------

  Future<List<CoupleTrivia>> fetchTrivia(
    String coupleId, {
    int limit = 50,
  }) async {
    final rows = await _client
        .from('couple_trivia')
        .select()
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(CoupleTrivia.fromJson).toList();
  }

  Future<CoupleTrivia> createTrivia({
    required String coupleId,
    required String authorId,
    required String questionText,
    required List<String> options,
    required int correctIndex,
  }) async {
    final cleanedOptions = options.map((o) => o.trim()).toList();
    final row = await _client
        .from('couple_trivia')
        .insert({
          'couple_id': coupleId,
          'author_id': authorId,
          'question_text': questionText.trim(),
          'options': cleanedOptions,
          'correct_index': correctIndex,
        })
        .select()
        .single();
    return CoupleTrivia.fromJson(row);
  }

  Future<CoupleTrivia> answerTrivia({
    required String triviaId,
    required int guessedIndex,
  }) async {
    final raw = await _client.rpc(
      'answer_couple_trivia',
      params: {
        'p_trivia_id': triviaId,
        'p_guessed_index': guessedIndex,
      },
    );
    return CoupleTrivia.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  Future<void> deleteTrivia(String triviaId) async {
    await _client.from('couple_trivia').delete().eq('id', triviaId);
  }

  RealtimeChannel subscribeToTrivia({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('play-trivia-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_trivia',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'couple_id',
            value: coupleId,
          ),
          callback: onEvent,
        )
        .subscribe();
    return channel;
  }

  // ---------------------------------------------------------------------------
  // 4. "This or That" — 2-Hour Sync Drop
  // ---------------------------------------------------------------------------

  Future<TotSession> getOrCreateTotSession() async {
    final raw = await _client.rpc('get_or_create_tot_session');
    final sessionRow = Map<String, dynamic>.from(raw as Map);
    final sessionId = sessionRow['id'] as String;
    return fetchTotSessionById(sessionId);
  }

  Future<TotSession> fetchTotSessionById(String sessionId) async {
    final row = await _client
        .from('couple_tot_sessions')
        .select('*, couple_tot_answers(*)')
        .eq('id', sessionId)
        .single();
    final hydrated = await _hydrateTotSessions([row]);
    return hydrated.first;
  }

  Future<List<TotSession>> fetchTotSessions(
    String coupleId, {
    int limit = 15,
  }) async {
    final rows = await _client
        .from('couple_tot_sessions')
        .select('*, couple_tot_answers(*)')
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return _hydrateTotSessions(rows);
  }

  Future<List<TotSession>> _hydrateTotSessions(
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return const [];

    final allPromptIds = <String>{};
    for (final row in rows) {
      final idsRaw = row['prompt_ids'];
      if (idsRaw is List) {
        for (final id in idsRaw) {
          allPromptIds.add(id.toString());
        }
      }
    }

    final promptsById = <String, TotPrompt>{};
    if (allPromptIds.isNotEmpty) {
      final promptRows = await _client
          .from('this_or_that_bank')
          .select()
          .inFilter('id', allPromptIds.toList());
      for (final pRow in promptRows) {
        final prompt = TotPrompt.fromJson(pRow);
        promptsById[prompt.id] = prompt;
      }
    }

    return rows.map((row) {
      final orderedPrompts = <TotPrompt>[];
      final idsRaw = row['prompt_ids'];
      if (idsRaw is List) {
        for (final id in idsRaw) {
          final prompt = promptsById[id.toString()];
          if (prompt != null) orderedPrompts.add(prompt);
        }
      }
      return TotSession.fromJson(row, prompts: orderedPrompts);
    }).toList();
  }

  Future<TotSession> submitTotAnswers({
    required String sessionId,
    required Map<String, String> answers,
  }) async {
    await _client.rpc(
      'submit_tot_answers',
      params: {
        'p_session_id': sessionId,
        'p_answers': answers,
      },
    );
    return fetchTotSessionById(sessionId);
  }

  RealtimeChannel subscribeToTot({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('play-tot-$coupleId');
    final filter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'couple_id',
      value: coupleId,
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_tot_sessions',
          filter: filter,
          callback: onEvent,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_tot_answers',
          filter: filter,
          callback: onEvent,
        )
        .subscribe();
    return channel;
  }

  // ---------------------------------------------------------------------------
  // 5. "Finish My Sentence" — 2-Hour Co-op Drop
  // ---------------------------------------------------------------------------

  Future<SentenceRound> getOrCreateSentenceRound() async {
    final raw = await _client.rpc('get_or_create_sentence_round');
    final roundRow = Map<String, dynamic>.from(raw as Map);
    final roundId = roundRow['id'] as String;
    return fetchSentenceRoundById(roundId);
  }

  Future<SentenceRound> fetchSentenceRoundById(String roundId) async {
    final row = await _client
        .from('couple_sentence_rounds')
        .select(_sentenceRoundSelect)
        .eq('id', roundId)
        .single();
    return SentenceRound.fromJson(row);
  }

  Future<List<SentenceRound>> fetchSentenceRounds(
    String coupleId, {
    int limit = 25,
  }) async {
    final rows = await _client
        .from('couple_sentence_rounds')
        .select(_sentenceRoundSelect)
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(SentenceRound.fromJson).toList();
  }

  Future<SentenceRound> submitSentenceAnswer({
    required String roundId,
    required String answerText,
  }) async {
    await _client.rpc(
      'submit_sentence_answer',
      params: {
        'p_round_id': roundId,
        'p_answer': answerText.trim(),
      },
    );
    return fetchSentenceRoundById(roundId);
  }

  RealtimeChannel subscribeToSentenceRounds({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('play-sentence-$coupleId');
    final filter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'couple_id',
      value: coupleId,
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_sentence_rounds',
          filter: filter,
          callback: onEvent,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_sentence_answers',
          filter: filter,
          callback: onEvent,
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribeChannel(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }
}

final playRepositoryProvider = Provider<PlayRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return PlayRepository(client);
});
