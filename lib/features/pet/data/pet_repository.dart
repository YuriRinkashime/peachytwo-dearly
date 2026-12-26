import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../domain/pet_models.dart';

class PetRepository {
  PetRepository(this._client);

  final SupabaseClient _client;

  Future<CouplePet?> fetchPet(String coupleId) async {
    final row = await _client
        .from('couple_pets')
        .select()
        .eq('couple_id', coupleId)
        .maybeSingle();
    if (row == null) return null;
    return CouplePet.fromJson(row);
  }

  Future<List<PetDiaryEntry>> fetchDiary(
    String coupleId, {
    int limit = 25,
  }) async {
    final rows = await _client
        .from('couple_pet_diary')
        .select()
        .eq('couple_id', coupleId)
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(PetDiaryEntry.fromJson).toList();
  }

  Future<CouplePet> adoptPet({
    required PetSpecies species,
    required String name,
  }) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'adopt_couple_pet',
      params: {
        'p_species': species.dbValue,
        'p_name': name.trim(),
      },
    );
    return CouplePet.fromJson(result);
  }

  Future<CouplePetCareResult> careForPet(PetCareAction action) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'care_for_couple_pet',
      params: {'p_action': action.dbValue},
    );
    return CouplePetCareResult.fromJson(result);
  }

  Future<int> awardTreats({
    required int amount,
    required String reason,
  }) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'award_couple_treats',
      params: {
        'p_amount': amount,
        'p_reason': reason,
      },
    );
    return (result['awarded'] as num?)?.toInt() ?? 0;
  }

  Future<CouplePet> equipAccessory(PetAccessory? accessory) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'equip_couple_pet_accessory',
      params: {'p_accessory': accessory?.dbValue},
    );
    return CouplePet.fromJson(result);
  }

  Future<PetDecorResult> purchaseOrEquipDecor({
    required String kind,
    required String itemId,
  }) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'purchase_or_equip_pet_decor',
      params: {
        'p_kind': kind,
        'p_item_id': itemId,
      },
    );
    return PetDecorResult.fromJson(result);
  }

  Future<({bool ok, String? reason, CouplePet? pet})> startAdventure(
    PetAdventureDestination destination,
  ) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'start_pet_adventure',
      params: {'p_destination': destination.dbValue},
    );
    final petJson = result['pet'];
    return (
      ok: result['ok'] == true,
      reason: result['reason'] as String?,
      pet: petJson is Map<String, dynamic> ? CouplePet.fromJson(petJson) : null,
    );
  }

  Future<PetAdventureClaimResult> claimAdventure() async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'claim_pet_adventure',
    );
    return PetAdventureClaimResult.fromJson(result);
  }

  Future<PetMinigameResult> completeMinigame(int score) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'complete_pet_minigame',
      params: {'p_score': score},
    );
    return PetMinigameResult.fromJson(result);
  }

  Future<PetDailyWishResult> claimDailyWish(String wishId) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'claim_pet_daily_wish',
      params: {'p_wish_id': wishId},
    );
    return PetDailyWishResult.fromJson(result);
  }

  RealtimeChannel subscribeToPet({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('couple-pet-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_pets',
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

  RealtimeChannel subscribeToDiary({
    required String coupleId,
    required void Function(PostgresChangePayload payload) onEvent,
  }) {
    final channel = _client.channel('couple-pet-diary-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'couple_pet_diary',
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

final petRepositoryProvider = Provider<PetRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return PetRepository(client);
});
