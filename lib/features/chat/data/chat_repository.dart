import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../domain/chat_models.dart';

class ChatRepository {
  ChatRepository(this._client);

  final SupabaseClient _client;

  /// Builds the exact insert payload for `couple_messages` (exposed for testing).
  static Map<String, dynamic> buildSendMessagePayload({
    required String coupleId,
    required String senderId,
    required String body,
    String? photoPath,
    String? audioPath,
    int? audioDurationMs,
    String? replyToId,
    String? sharedPostId,
    String? quotedNoteText,
  }) {
    final cleanPhoto = photoPath?.trim();
    final cleanAudio = audioPath?.trim();
    final cleanReply = replyToId?.trim();
    final cleanShared = sharedPostId?.trim();
    final cleanQuoted = quotedNoteText?.trim();
    final truncatedQuoted = cleanQuoted != null && cleanQuoted.isNotEmpty
        ? (cleanQuoted.length > CoupleMessage.maxQuotedNoteLength
              ? cleanQuoted.substring(0, CoupleMessage.maxQuotedNoteLength)
              : cleanQuoted)
        : null;

    return {
      'couple_id': coupleId,
      'sender_id': senderId,
      'body': body.trim(),
      if (cleanPhoto != null && cleanPhoto.isNotEmpty) 'photo_path': cleanPhoto,
      if (cleanAudio != null && cleanAudio.isNotEmpty) 'audio_path': cleanAudio,
      if (cleanAudio != null &&
          cleanAudio.isNotEmpty &&
          audioDurationMs != null)
        'audio_duration_ms': ChatVoiceLogic.clampDurationMs(audioDurationMs),
      if (cleanReply != null && cleanReply.isNotEmpty) 'reply_to_id': cleanReply,
      if (cleanShared != null && cleanShared.isNotEmpty)
        'shared_post_id': cleanShared,
      'quoted_note_text': ?truncatedQuoted,
    };
  }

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
    String? audioPath,
    int? audioDurationMs,
    String? replyToId,
    String? sharedPostId,
    String? quotedNoteText,
  }) async {
    final row = await _client
        .from('couple_messages')
        .insert(
          buildSendMessagePayload(
            coupleId: coupleId,
            senderId: senderId,
            body: body,
            photoPath: photoPath,
            audioPath: audioPath,
            audioDurationMs: audioDurationMs,
            replyToId: replyToId,
            sharedPostId: sharedPostId,
            quotedNoteText: quotedNoteText,
          ),
        )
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
