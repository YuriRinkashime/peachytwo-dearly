import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../onboarding/domain/couple_models.dart';
import '../domain/dashboard_models.dart';

class DashboardRepository {
  DashboardRepository(this._client);

  final SupabaseClient _client;

  // ---------------------------------------------------------------------------
  // 1. Live Mood & Status Pills
  // ---------------------------------------------------------------------------

  Future<List<PartnerStatus>> fetchStatuses(String coupleId) async {
    final rows = await _client
        .from('couple_statuses')
        .select()
        .eq('couple_id', coupleId)
        .order('updated_at', ascending: false);
    return rows.map(PartnerStatus.fromJson).toList();
  }

  Future<PartnerStatus> upsertStatus({
    required String userId,
    required String coupleId,
    required String moodEmoji,
    required String moodLabel,
    String? statusNote,
    DateTime? statusExpiresAt,
    NowPlayingType? nowPlayingType,
    String? nowPlayingTitle,
    String? nowPlayingUrl,
  }) async {
    final cleanNote = statusNote?.trim();
    final cleanTitle = nowPlayingTitle?.trim();
    final cleanUrl = nowPlayingUrl?.trim();
    final hasNowPlaying =
        nowPlayingType != null && cleanTitle != null && cleanTitle.isNotEmpty;
    final row = await _client
        .from('couple_statuses')
        .upsert(
          {
            'user_id': userId,
            'couple_id': coupleId,
            'mood_emoji': moodEmoji.trim(),
            'mood_label': moodLabel.trim(),
            'status_note': (cleanNote == null || cleanNote.isEmpty)
                ? null
                : cleanNote,
            'status_expires_at': statusExpiresAt?.toUtc().toIso8601String(),
            'now_playing_type': hasNowPlaying ? nowPlayingType.dbValue : null,
            'now_playing_title': hasNowPlaying ? cleanTitle : null,
            'now_playing_url':
                (hasNowPlaying && cleanUrl != null && cleanUrl.isNotEmpty)
                ? cleanUrl
                : null,
            'partner_reaction': null,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          },
          onConflict: 'user_id',
        )
        .select()
        .single();
    return PartnerStatus.fromJson(row);
  }

  Future<PartnerStatus> reactToPartnerStatus({
    required String targetUserId,
    required String? reaction,
  }) async {
    final raw = await _client.rpc<Map<String, dynamic>>(
      'react_to_partner_status',
      params: {
        'p_target_user_id': targetUserId,
        'p_reaction': reaction?.trim().isEmpty == true ? null : reaction?.trim(),
      },
    );
    return PartnerStatus.fromJson(raw);
  }

  RealtimeChannel subscribeToStatuses({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('dashboard-statuses-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_statuses',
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
  // 2. Smart Couple-Type Countdowns
  // ---------------------------------------------------------------------------

  Future<List<CoupleCountdown>> fetchCountdowns(String coupleId) async {
    final rows = await _client
        .from('couple_countdowns')
        .select()
        .eq('couple_id', coupleId)
        .order('is_primary', ascending: false)
        .order('target_date', ascending: true);
    return rows.map(CoupleCountdown.fromJson).toList();
  }

  Future<CoupleCountdown> createCountdown({
    required String coupleId,
    required String createdBy,
    required String title,
    required DateTime targetDate,
    required String iconEmoji,
    bool isPrimary = false,
  }) async {
    if (isPrimary) {
      await _client
          .from('couple_countdowns')
          .update({'is_primary': false})
          .eq('couple_id', coupleId)
          .eq('is_primary', true);
    }

    final row = await _client
        .from('couple_countdowns')
        .insert({
          'couple_id': coupleId,
          'created_by': createdBy,
          'title': title.trim(),
          'target_date': formatSqlDate(targetDate),
          'icon_emoji': iconEmoji.trim(),
          'is_primary': isPrimary,
        })
        .select()
        .single();
    return CoupleCountdown.fromJson(row);
  }

  Future<CoupleCountdown> updateCountdown({
    required String id,
    required String coupleId,
    required String title,
    required DateTime targetDate,
    required String iconEmoji,
    required bool isPrimary,
  }) async {
    if (isPrimary) {
      await _client
          .from('couple_countdowns')
          .update({'is_primary': false})
          .eq('couple_id', coupleId)
          .neq('id', id)
          .eq('is_primary', true);
    }

    final row = await _client
        .from('couple_countdowns')
        .update({
          'title': title.trim(),
          'target_date': formatSqlDate(targetDate),
          'icon_emoji': iconEmoji.trim(),
          'is_primary': isPrimary,
        })
        .eq('id', id)
        .select()
        .single();
    return CoupleCountdown.fromJson(row);
  }

  Future<void> deleteCountdown(String id) async {
    await _client.from('couple_countdowns').delete().eq('id', id);
  }

  RealtimeChannel subscribeToCountdowns({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('dashboard-countdowns-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_countdowns',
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
  // 3. Sticky Love Notes
  // ---------------------------------------------------------------------------

  Future<List<LoveNote>> fetchLoveNotes(
    String coupleId, {
    int limit = 20,
  }) async {
    final rows = await _client
        .from('love_notes')
        .select()
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(LoveNote.fromJson).toList();
  }

  Future<LoveNote> createLoveNote({
    required String coupleId,
    required String authorId,
    required String content,
    required LoveNoteTint paperTint,
  }) async {
    final row = await _client
        .from('love_notes')
        .insert({
          'couple_id': coupleId,
          'author_id': authorId,
          'content': content.trim(),
          'paper_tint': paperTint.dbValue,
          'is_hearted': false,
        })
        .select()
        .single();
    return LoveNote.fromJson(row);
  }

  Future<LoveNote> toggleLoveNoteHeart({
    required String id,
    required bool isHearted,
  }) async {
    final row = await _client
        .from('love_notes')
        .update({'is_hearted': isHearted})
        .eq('id', id)
        .select()
        .single();
    return LoveNote.fromJson(row);
  }

  Future<void> deleteLoveNote(String id) async {
    await _client.from('love_notes').delete().eq('id', id);
  }

  RealtimeChannel subscribeToLoveNotes({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('dashboard-love-notes-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'love_notes',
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
  // 4. Shared Quick-List
  // ---------------------------------------------------------------------------

  Future<List<SharedListItem>> fetchSharedListItems(String coupleId) async {
    final rows = await _client
        .from('shared_list_items')
        .select()
        .eq('couple_id', coupleId)
        .order('is_done', ascending: true)
        .order('created_at', ascending: false);
    return rows.map(SharedListItem.fromJson).toList();
  }

  Future<SharedListItem> addSharedListItem({
    required String coupleId,
    required String createdBy,
    required String title,
    required SharedListCategory category,
  }) async {
    final row = await _client
        .from('shared_list_items')
        .insert({
          'couple_id': coupleId,
          'created_by': createdBy,
          'title': title.trim(),
          'category': category.dbValue,
          'is_done': false,
        })
        .select()
        .single();
    return SharedListItem.fromJson(row);
  }

  Future<SharedListItem> toggleSharedListItem({
    required String id,
    required bool isDone,
    required String? completedBy,
  }) async {
    final row = await _client
        .from('shared_list_items')
        .update({
          'is_done': isDone,
          'completed_by': isDone ? completedBy : null,
        })
        .eq('id', id)
        .select()
        .single();
    return SharedListItem.fromJson(row);
  }

  Future<void> deleteSharedListItem(String id) async {
    await _client.from('shared_list_items').delete().eq('id', id);
  }

  Future<void> clearCompletedListItems(String coupleId) async {
    await _client
        .from('shared_list_items')
        .delete()
        .eq('couple_id', coupleId)
        .eq('is_done', true);
  }

  RealtimeChannel subscribeToSharedList({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('dashboard-shared-list-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'shared_list_items',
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

final dashboardRepositoryProvider = Provider<DashboardRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return DashboardRepository(client);
});
