import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../domain/chat_models.dart';

class ChatRepository {
  ChatRepository(this._client);

  final SupabaseClient _client;

  Future<List<CoupleMessage>> fetchMessages(
    String coupleId, {
    int limit = 120,
  }) async {
    final rows = await _client
        .from('couple_messages')
        .select()
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(CoupleMessage.fromJson).toList();
  }

  Future<CoupleMessage> sendMessage({
    required String coupleId,
    required String senderId,
    required String body,
    String? photoPath,
    String? replyToId,
  }) async {
    final row = await _client
        .from('couple_messages')
        .insert({
          'couple_id': coupleId,
          'sender_id': senderId,
          'body': body.trim(),
          'photo_path': ?photoPath,
          'reply_to_id': ?replyToId,
        })
        .select()
        .single();
    return CoupleMessage.fromJson(row);
  }

  Future<void> markPartnerMessagesRead({
    required String coupleId,
    required String myUserId,
  }) async {
    await _client
        .from('couple_messages')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('couple_id', coupleId)
        .neq('sender_id', myUserId)
        .isFilter('read_at', null);
  }

  Future<CoupleMessage> setReaction({
    required String messageId,
    required String? emoji,
  }) async {
    final row = await _client
        .from('couple_messages')
        .update({'reaction_emoji': emoji})
        .eq('id', messageId)
        .select()
        .single();
    return CoupleMessage.fromJson(row);
  }

  Future<void> deleteMessage(String messageId) async {
    await _client.from('couple_messages').delete().eq('id', messageId);
  }

  RealtimeChannel subscribeToMessages({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('couple-chat-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_messages',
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

final chatRepositoryProvider = Provider<ChatRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return ChatRepository(client);
});
