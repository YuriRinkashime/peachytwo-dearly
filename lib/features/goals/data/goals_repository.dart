import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../domain/goals_models.dart';

class GoalsRepository {
  GoalsRepository(this._client);

  final SupabaseClient _client;

  // ---------------------------------------------------------------------------
  // 1. Bucket List (`couple_bucket_items`)
  // ---------------------------------------------------------------------------

  Future<List<BucketItem>> fetchBucketItems(String coupleId) async {
    final rows = await _client
        .from('couple_bucket_items')
        .select()
        .eq('couple_id', coupleId)
        .order('is_completed', ascending: true)
        .order('created_at', ascending: false);
    return rows.map(BucketItem.fromJson).toList();
  }

  Future<BucketItem> createBucketItem({
    required String coupleId,
    required String createdBy,
    required String title,
    required BucketCategory category,
    String notes = '',
  }) async {
    final row = await _client
        .from('couple_bucket_items')
        .insert({
          'couple_id': coupleId,
          'created_by': createdBy,
          'title': title.trim(),
          'category': category.dbValue,
          'notes': notes.trim(),
        })
        .select()
        .single();
    return BucketItem.fromJson(row);
  }

  Future<BucketItem> updateBucketItem({
    required String itemId,
    String? title,
    BucketCategory? category,
    String? notes,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? proofPhotoPath,
    bool clearProofPhoto = false,
  }) async {
    final payload = <String, dynamic>{};
    if (title != null) payload['title'] = title.trim();
    if (category != null) payload['category'] = category.dbValue;
    if (notes != null) payload['notes'] = notes.trim();
    if (isCompleted != null) payload['is_completed'] = isCompleted;
    if (clearCompletedAt) {
      payload['completed_at'] = null;
    } else if (completedAt != null) {
      payload['completed_at'] = completedAt.toUtc().toIso8601String();
    }
    if (clearProofPhoto) {
      payload['proof_photo_path'] = null;
    } else if (proofPhotoPath != null) {
      payload['proof_photo_path'] = proofPhotoPath;
    }

    final row = await _client
        .from('couple_bucket_items')
        .update(payload)
        .eq('id', itemId)
        .select()
        .single();
    return BucketItem.fromJson(row);
  }

  Future<void> deleteBucketItem(String itemId) async {
    await _client.from('couple_bucket_items').delete().eq('id', itemId);
  }

  RealtimeChannel subscribeToBucketItems({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('couple-bucket-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_bucket_items',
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
  // 2. Date Fund Savings Jars (`couple_savings_jars`, `couple_savings_logs`)
  // ---------------------------------------------------------------------------

  Future<List<SavingsJar>> fetchSavingsJars(String coupleId) async {
    final rows = await _client
        .from('couple_savings_jars')
        .select()
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false);
    return rows.map(SavingsJar.fromJson).toList();
  }

  Future<List<SavingsLog>> fetchSavingsLogs(
    String coupleId, {
    int limit = 150,
  }) async {
    final rows = await _client
        .from('couple_savings_logs')
        .select()
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(SavingsLog.fromJson).toList();
  }

  Future<SavingsJar> createSavingsJar({
    required String coupleId,
    required String createdBy,
    required String title,
    required String emoji,
    required String currency,
    required double targetAmount,
    DateTime? targetDate,
  }) async {
    final row = await _client
        .from('couple_savings_jars')
        .insert({
          'couple_id': coupleId,
          'created_by': createdBy,
          'title': title.trim(),
          'emoji': emoji.trim().isEmpty ? '🫙' : emoji.trim(),
          'currency': currency.trim().isEmpty ? '₱' : currency.trim(),
          'target_amount': double.parse(targetAmount.toStringAsFixed(2)),
          if (targetDate != null)
            'target_date': _formatDateOnly(targetDate),
        })
        .select()
        .single();
    return SavingsJar.fromJson(row);
  }

  Future<SavingsJar> updateSavingsJar({
    required String jarId,
    required String title,
    required String emoji,
    required String currency,
    required double targetAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
  }) async {
    final row = await _client
        .from('couple_savings_jars')
        .update({
          'title': title.trim(),
          'emoji': emoji.trim().isEmpty ? '🫙' : emoji.trim(),
          'currency': currency.trim().isEmpty ? '₱' : currency.trim(),
          'target_amount': double.parse(targetAmount.toStringAsFixed(2)),
          'target_date': clearTargetDate
              ? null
              : (targetDate != null ? _formatDateOnly(targetDate) : null),
        })
        .eq('id', jarId)
        .select()
        .single();
    return SavingsJar.fromJson(row);
  }

  Future<void> deleteSavingsJar(String jarId) async {
    await _client.from('couple_savings_jars').delete().eq('id', jarId);
  }

  Future<SavingsContributionResult> logSavingsContribution({
    required String jarId,
    required double amount,
    String? note,
  }) async {
    final raw = await _client.rpc(
      'log_savings_contribution',
      params: {
        'p_jar_id': jarId,
        'p_amount': double.parse(amount.toStringAsFixed(2)),
        'p_note': note?.trim(),
      },
    );
    return SavingsContributionResult.fromRpc(
      Map<String, dynamic>.from(raw as Map),
    );
  }

  RealtimeChannel subscribeToSavings({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onJarEvent,
    required void Function(PostgresChangePayload payload) onLogEvent,
  }) {
    final channel = _client.channel('couple-savings-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_savings_jars',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'couple_id',
            value: coupleId,
          ),
          callback: onJarEvent,
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_savings_logs',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'couple_id',
            value: coupleId,
          ),
          callback: onLogEvent,
        )
        .subscribe();
    return channel;
  }

  // ---------------------------------------------------------------------------
  // 3. Open-When Time Capsules (`couple_time_capsules` + RPCs)
  // ---------------------------------------------------------------------------

  Future<List<TimeCapsule>> fetchTimeCapsules() async {
    final raw = await _client.rpc('get_couple_time_capsules');
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => TimeCapsule.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  Future<TimeCapsule> createTimeCapsule({
    required String coupleId,
    required String authorId,
    required String title,
    required String occasionLabel,
    required String messageBody,
    String? photoPath,
    required DateTime unlockAt,
  }) async {
    final row = await _client
        .from('couple_time_capsules')
        .insert({
          'couple_id': coupleId,
          'author_id': authorId,
          'title': title.trim(),
          'occasion_label': occasionLabel.trim().isEmpty
              ? 'Future Date'
              : occasionLabel.trim(),
          'message_body': messageBody.trim(),
          if (photoPath != null && photoPath.trim().isNotEmpty)
            'photo_path': photoPath.trim(),
          'unlock_at': unlockAt.toUtc().toIso8601String(),
        })
        .select()
        .single();
    return TimeCapsule.fromJson(row);
  }

  Future<TimeCapsule> openTimeCapsule(String capsuleId) async {
    final raw = await _client.rpc(
      'open_time_capsule',
      params: {'p_capsule_id': capsuleId},
    );
    return TimeCapsule.fromJson(Map<String, dynamic>.from(raw as Map));
  }

  Future<void> deleteTimeCapsule(String capsuleId) async {
    await _client.from('couple_time_capsules').delete().eq('id', capsuleId);
  }

  RealtimeChannel subscribeToTimeCapsules({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('couple-capsules-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_time_capsules',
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

  String _formatDateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

final goalsRepositoryProvider = Provider<GoalsRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return GoalsRepository(client);
});
