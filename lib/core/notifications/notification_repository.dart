import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_provider.dart';
import 'notification_models.dart';

class NotificationRepository {
  NotificationRepository(this._client);

  final SupabaseClient _client;

  Future<List<CoupleNotification>> fetchNotifications({int limit = 50}) async {
    final rows = await _client
        .from('couple_notifications')
        .select()
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(CoupleNotification.fromJson).toList();
  }

  Future<void> markAsRead(String notificationId) async {
    await _client
        .from('couple_notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  Future<void> markAllAsRead(String recipientId) async {
    await _client
        .from('couple_notifications')
        .update({'is_read': true})
        .eq('recipient_id', recipientId)
        .eq('is_read', false);
  }

  Future<int> markNotificationsReadByType(List<String> types) async {
    if (types.isEmpty) return 0;
    final raw = await _client.rpc<Object?>(
      'mark_notifications_read_by_type',
      params: {'p_types': types},
    );
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return 0;
  }

  Future<int> clearReadNotifications() async {
    final raw = await _client.rpc<Object?>('clear_read_notifications');
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return 0;
  }

  Future<BoopSendResult> sendPartnerBoop({String? message}) async {
    final raw = await _client.rpc<Object?>(
      'send_partner_boop',
      params: {
        'p_message': message?.trim().isEmpty ?? true ? null : message!.trim(),
      },
    );
    return BoopSendResult.fromRpc(raw);
  }

  Future<int> fetchBoopCooldownSeconds() async {
    final raw = await _client.rpc<Object?>('get_boop_cooldown_seconds');
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return 0;
  }

  RealtimeChannel subscribeToNotifications({
    required String userId,
    required void Function(CoupleNotification notification) onInsert,
    required void Function(CoupleNotification notification) onUpdate,
    void Function(String deletedId)? onDelete,
  }) {
    final channel = _client.channel('couple-notifications-$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'couple_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'recipient_id',
            value: userId,
          ),
          callback: (payload) {
            if (payload.newRecord.isNotEmpty) {
              onInsert(CoupleNotification.fromJson(payload.newRecord));
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'couple_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'recipient_id',
            value: userId,
          ),
          callback: (payload) {
            if (payload.newRecord.isNotEmpty) {
              onUpdate(CoupleNotification.fromJson(payload.newRecord));
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'couple_notifications',
          callback: (payload) {
            final oldId = payload.oldRecord['id'] as String?;
            if (oldId != null) {
              onDelete?.call(oldId);
            }
          },
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribeChannel(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }
}

final notificationRepositoryProvider = Provider<NotificationRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return NotificationRepository(client);
});
