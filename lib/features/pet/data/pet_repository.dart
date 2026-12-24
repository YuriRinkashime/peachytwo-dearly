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

  Future<void> unsubscribeChannel(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }
}

final petRepositoryProvider = Provider<PetRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return PetRepository(client);
});
