import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../domain/decide_models.dart';

class DecideRepository {
  DecideRepository(this._client);

  final SupabaseClient _client;

  // ---------------------------------------------------------------------------
  // 1. Starter Pack & Cards
  // ---------------------------------------------------------------------------

  Future<int> seedStarterPack() async {
    final result = await _client.rpc('seed_decide_starter_pack');
    if (result is int) return result;
    if (result is num) return result.toInt();
    return 0;
  }

  Future<List<DecideCard>> fetchCards(String coupleId) async {
    final rows = await _client
        .from('decide_cards')
        .select()
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false);
    return rows.map(DecideCard.fromJson).toList();
  }

  Future<DecideCard> createCard({
    required String coupleId,
    required String createdBy,
    required DecideCategory category,
    required String title,
    String? subtitle,
    required String emoji,
    String? vibeTag,
  }) async {
    final cleanSubtitle = subtitle?.trim();
    final cleanVibe = vibeTag?.trim();
    final row = await _client
        .from('decide_cards')
        .insert({
          'couple_id': coupleId,
          'created_by': createdBy,
          'category': category.dbValue,
          'title': title.trim(),
          'subtitle': (cleanSubtitle == null || cleanSubtitle.isEmpty)
              ? null
              : cleanSubtitle,
          'emoji': emoji.trim().isEmpty ? category.emoji : emoji.trim(),
          'vibe_tag': (cleanVibe == null || cleanVibe.isEmpty)
              ? null
              : cleanVibe,
          'is_preset': false,
          'is_archived': false,
        })
        .select()
        .single();
    return DecideCard.fromJson(row);
  }

  Future<DecideCard> setCardArchived({
    required String cardId,
    required bool isArchived,
  }) async {
    final row = await _client
        .from('decide_cards')
        .update({'is_archived': isArchived})
        .eq('id', cardId)
        .select()
        .single();
    return DecideCard.fromJson(row);
  }

  Future<void> deleteCard(String cardId) async {
    await _client.from('decide_cards').delete().eq('id', cardId);
  }

  RealtimeChannel subscribeToCards({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('decide-cards-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'decide_cards',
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
  // 2. Swipes
  // ---------------------------------------------------------------------------

  Future<List<DecideSwipe>> fetchSwipes(String coupleId) async {
    final rows = await _client
        .from('decide_swipes')
        .select()
        .eq('couple_id', coupleId)
        .order('swiped_at', ascending: false);
    return rows.map(DecideSwipe.fromJson).toList();
  }

  /// Fetches card IDs that the paired partner has already swiped on,
  /// WITHOUT exposing whether they swiped Yes or No.
  Future<Set<String>> fetchPartnerSwipedCardIds() async {
    final raw = await _client.rpc<Object?>(
      'get_decide_partner_swiped_card_ids',
    );
    if (raw is List) {
      return raw
          .map((e) => e?.toString().trim() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
    }
    return const <String>{};
  }

  Future<DecideSwipeResult> recordSwipe({
    required String cardId,
    required bool liked,
  }) async {
    final raw = await _client.rpc(
      'record_decide_swipe',
      params: {
        'p_card_id': cardId,
        'p_liked': liked,
      },
    );
    return DecideSwipeResult.fromRpc(raw);
  }

  Future<void> deleteOwnSwipe({
    required String cardId,
    required String userId,
  }) async {
    await _client
        .from('decide_swipes')
        .delete()
        .eq('card_id', cardId)
        .eq('user_id', userId);
  }

  Future<void> resetPassedSwipes({
    required String coupleId,
    required String userId,
    required List<String> cardIds,
  }) async {
    if (cardIds.isEmpty) return;
    await _client
        .from('decide_swipes')
        .delete()
        .eq('couple_id', coupleId)
        .eq('user_id', userId)
        .eq('liked', false)
        .inFilter('card_id', cardIds);
  }

  RealtimeChannel subscribeToSwipes({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('decide-swipes-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'decide_swipes',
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
  // 3. Matches
  // ---------------------------------------------------------------------------

  Future<List<DecideMatch>> fetchMatches(String coupleId) async {
    final rows = await _client
        .from('decide_matches')
        .select()
        .eq('couple_id', coupleId)
        .order('is_completed', ascending: true)
        .order('matched_at', ascending: false);
    return rows.map(DecideMatch.fromJson).toList();
  }

  Future<DecideMatch> setMatchCompleted({
    required String matchId,
    required bool isCompleted,
  }) async {
    final row = await _client
        .from('decide_matches')
        .update({
          'is_completed': isCompleted,
          'completed_at': isCompleted
              ? DateTime.now().toUtc().toIso8601String()
              : null,
        })
        .eq('id', matchId)
        .select()
        .single();
    return DecideMatch.fromJson(row);
  }

  Future<void> deleteMatch(String matchId) async {
    await _client.from('decide_matches').delete().eq('id', matchId);
  }

  RealtimeChannel subscribeToMatches({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('decide-matches-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'decide_matches',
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

  Future<void> unsubscribeChannel(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }
}

final decideRepositoryProvider = Provider<DecideRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return DecideRepository(client);
});
