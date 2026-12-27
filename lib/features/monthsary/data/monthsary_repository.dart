import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../onboarding/domain/couple_models.dart';
import '../domain/monthsary_models.dart';

class MonthsaryRepository {
  MonthsaryRepository(this._client);

  final SupabaseClient _client;

  Future<List<MonthsaryEntry>> fetchEntries(String coupleId) async {
    final rows = await _client
        .from('monthsary_entries')
        .select()
        .eq('couple_id', coupleId)
        .order('month_number', ascending: false);
    return rows.map(MonthsaryEntry.fromJson).toList();
  }

  Future<MonthsaryEntry> ensureEntry({
    required String coupleId,
    required int monthNumber,
    required DateTime targetDate,
  }) async {
    final row = await _client
        .from('monthsary_entries')
        .upsert(
          {
            'couple_id': coupleId,
            'month_number': monthNumber,
            'target_date': formatSqlDate(targetDate),
          },
          onConflict: 'couple_id,month_number',
        )
        .select()
        .single();
    return MonthsaryEntry.fromJson(row);
  }

  Future<MonthsaryEntry> updateEntryNotes({
    required String entryId,
    required String planSummary,
    required String ideasNotes,
  }) async {
    final row = await _client
        .from('monthsary_entries')
        .update({
          'plan_summary': planSummary.trim(),
          'ideas_notes': ideasNotes.trim(),
        })
        .eq('id', entryId)
        .select()
        .single();
    return MonthsaryEntry.fromJson(row);
  }

  /// Fetches all items for the caller's active couple via the server-enforced
  /// `get_monthsary_items_for_entry` RPC so locked partner surprises are masked
  /// server-side.
  Future<List<MonthsaryItem>> fetchItems(String coupleId) async {
    return fetchItemsForEntry(null);
  }

  /// Fetches items for a specific [entryId] (or all couple entries when `null`)
  /// using `get_monthsary_items_for_entry`.
  Future<List<MonthsaryItem>> fetchItemsForEntry(String? entryId) async {
    final raw = await _client.rpc<List<dynamic>>(
      'get_monthsary_items_for_entry',
      params: {'p_entry_id': entryId},
    );
    return [
      for (final row in raw)
        if (row is Map) MonthsaryItem.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<MonthsaryItem> addItem({
    required String entryId,
    required String coupleId,
    required String createdBy,
    required MonthsaryItemType itemType,
    required String title,
    String? url,
    String? storagePath,
    String? note,
    bool isHiddenUntilDay = false,
  }) async {
    final cleanUrl = url?.trim();
    final cleanNote = note?.trim();
    final cleanPath = storagePath?.trim();
    final row = await _client
        .from('monthsary_items')
        .insert({
          'entry_id': entryId,
          'couple_id': coupleId,
          'item_type': itemType.dbValue,
          'title': title.trim(),
          'url': (cleanUrl == null || cleanUrl.isEmpty) ? null : cleanUrl,
          'storage_path': (cleanPath == null || cleanPath.isEmpty)
              ? null
              : cleanPath,
          'note': (cleanNote == null || cleanNote.isEmpty) ? null : cleanNote,
          'is_done': false,
          'is_hidden_until_day': itemType.isGift && isHiddenUntilDay,
          'created_by': createdBy,
        })
        .select()
        .single();
    return MonthsaryItem.fromJson(row);
  }

  Future<MonthsaryItem> revealItemEarly(String itemId) async {
    final raw = await _client.rpc<Map<String, dynamic>>(
      'reveal_monthsary_item_early',
      params: {'p_item_id': itemId},
    );
    return MonthsaryItem.fromJson(raw);
  }

  Future<MonthsaryItem> setTodoDone({
    required String itemId,
    required bool isDone,
  }) async {
    final row = await _client
        .from('monthsary_items')
        .update({'is_done': isDone})
        .eq('id', itemId)
        .select()
        .single();
    return MonthsaryItem.fromJson(row);
  }

  Future<void> deleteItem(String itemId) async {
    await _client.from('monthsary_items').delete().eq('id', itemId);
  }

  RealtimeChannel subscribeToEntries({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('monthsary-entries-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'monthsary_entries',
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

  RealtimeChannel subscribeToItems({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('monthsary-items-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'monthsary_items',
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

final monthsaryRepositoryProvider = Provider<MonthsaryRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return MonthsaryRepository(client);
});
