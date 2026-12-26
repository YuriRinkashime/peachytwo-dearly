import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../domain/doodle_models.dart';

class DoodleRepository {
  DoodleRepository(this._client);

  final SupabaseClient _client;

  Future<List<CoupleDoodle>> fetchDoodles(
    String coupleId, {
    int limit = 25,
  }) async {
    final rows = await _client
        .from('couple_doodles')
        .select()
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(CoupleDoodle.fromJson).toList();
  }

  Future<({CoupleDoodle doodle, String? messageId})> publishDoodle({
    required String imagePath,
    String caption = '',
    required bool pinToHome,
    required bool sendToChat,
  }) async {
    final raw = await _client.rpc(
      'publish_couple_doodle',
      params: {
        'p_image_path': imagePath,
        'p_caption': caption.trim(),
        'p_pin_to_home': pinToHome,
        'p_send_to_chat': sendToChat,
      },
    );
    final map = Map<String, dynamic>.from(raw as Map);
    final doodleMap = Map<String, dynamic>.from(map['doodle'] as Map);
    return (
      doodle: CoupleDoodle.fromJson(doodleMap),
      messageId: map['message_id'] as String?,
    );
  }

  Future<CoupleDoodle> reactToDoodle({
    required String doodleId,
    required String? reaction,
  }) async {
    final raw = await _client.rpc<Map<String, dynamic>>(
      'react_to_couple_doodle',
      params: {
        'p_doodle_id': doodleId,
        'p_reaction': reaction?.trim().isEmpty == true ? null : reaction?.trim(),
      },
    );
    return CoupleDoodle.fromJson(raw);
  }

  Future<void> deleteDoodle(String doodleId) async {
    await _client.from('couple_doodles').delete().eq('id', doodleId);
  }

  RealtimeChannel subscribeToDoodles({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('couple-doodles-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_doodles',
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

final doodleRepositoryProvider = Provider<DoodleRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return DoodleRepository(client);
});
