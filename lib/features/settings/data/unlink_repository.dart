import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../domain/unlink_models.dart';

class UnlinkRepository {
  UnlinkRepository(this._client);

  final SupabaseClient _client;

  Future<UnlinkRequest?> fetchPendingRequest() async {
    final row = await _client
        .from('unlink_requests')
        .select()
        .eq('status', 'pending')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (row == null) return null;
    return UnlinkRequest.fromJson(row);
  }

  Future<UnlinkRequest> requestUnlink({
    required UnlinkReason reason,
    String? closingMessage,
  }) async {
    final cleanMsg = closingMessage?.trim();
    final raw = await _client.rpc<Map<String, dynamic>>(
      'request_couple_unlink',
      params: {
        'p_reason_code': reason.dbValue,
        'p_closing_message': (cleanMsg == null || cleanMsg.isEmpty)
            ? null
            : cleanMsg,
      },
    );
    return UnlinkRequest.fromJson(raw);
  }

  Future<UnlinkRequest> cancelUnlink(String requestId) async {
    final raw = await _client.rpc<Map<String, dynamic>>(
      'cancel_couple_unlink',
      params: {'p_request_id': requestId},
    );
    return UnlinkRequest.fromJson(raw);
  }

  Future<UnlinkRequest> confirmUnlink(String requestId) async {
    final raw = await _client.rpc<Map<String, dynamic>>(
      'confirm_couple_unlink',
      params: {'p_request_id': requestId},
    );
    return UnlinkRequest.fromJson(raw);
  }

  RealtimeChannel subscribeToUnlinkChanges({
    required String coupleId,
    required void Function() onRequestChanged,
    required void Function() onCoupleDeleted,
  }) {
    final channel = _client.channel('unlink-watch-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'unlink_requests',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'couple_id',
            value: coupleId,
          ),
          callback: (_) => onRequestChanged(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'couples',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: coupleId,
          ),
          callback: (_) => onCoupleDeleted(),
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribeChannel(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }
}

final unlinkRepositoryProvider = Provider<UnlinkRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return UnlinkRepository(client);
});

String friendlyUnlinkError(Object error) {
  if (error is PostgrestException) {
    final msg = error.message.toUpperCase();
    if (msg.contains('UNLINK_ALREADY_PENDING')) {
      return 'There is already a gentle unlink request waiting for a response.';
    }
    if (msg.contains('PARTNER_CONFIRMATION_REQUIRED')) {
      return 'Waiting on your partner to confirm first (or 7 days after your request).';
    }
    if (msg.contains('UNLINK_REQUEST_NOT_PENDING') ||
        msg.contains('UNLINK_REQUEST_NOT_FOUND')) {
      return 'That unlink request is no longer active.';
    }
    if (msg.contains('INVALID_CLOSING_MESSAGE')) {
      return 'Please keep your closing message under 240 characters.';
    }
    if (msg.contains('NO_ACTIVE_COUPLE')) {
      return 'You’re not currently linked to a couple space.';
    }
    return error.message;
  }
  return 'Could not connect right now. Check your internet connection and try again.';
}
