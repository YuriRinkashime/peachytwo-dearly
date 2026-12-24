import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../home/presentation/dashboard_providers.dart';
import '../data/pet_repository.dart';
import '../domain/pet_models.dart';

// A local event only. Realtime refreshes and partner rewards must stay silent.
class TreatAwards extends Notifier<int> {
  @override
  int build() => 0;

  void earned() => state++;
}

final treatAwardsProvider = NotifierProvider<TreatAwards, int>(TreatAwards.new);

class CouplePetController extends AsyncNotifier<CouplePet?> {
  @override
  Future<CouplePet?> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(petRepositoryProvider);
    if (coupleId == null || repo == null) return null;

    final channel = repo.subscribeToPet(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchPet(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    if (payload.eventType == PostgresChangeEvent.delete) {
      state = const AsyncData(null);
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      state = AsyncData(CouplePet.fromJson(payload.newRecord));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(petRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchPet(coupleId));
  }

  Future<CouplePet> adoptOrRename({
    required PetSpecies species,
    required String name,
  }) async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final saved = await repo.adoptPet(species: species, name: name);
    state = AsyncData(saved);
    return saved;
  }

  Future<CouplePetCareResult> care(PetCareAction action) async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final result = await repo.careForPet(action);
    if (result.pet != null) {
      state = AsyncData(result.pet);
    }
    return result;
  }

  Future<CouplePet> equipAccessory(PetAccessory? accessory) async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final saved = await repo.equipAccessory(accessory);
    state = AsyncData(saved);
    return saved;
  }

  /// Safely awards Peach Treats (best-effort, daily-capped server-side).
  Future<int> awardTreats({required int amount, required String reason}) async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) return 0;
    try {
      final awarded = await repo.awardTreats(amount: amount, reason: reason);
      if (awarded > 0 && ref.mounted) {
        ref.read(treatAwardsProvider.notifier).earned();
        unawaited(refresh());
      }
      return awarded;
    } catch (_) {
      return 0;
    }
  }
}

final couplePetProvider =
    AsyncNotifierProvider<CouplePetController, CouplePet?>(
      CouplePetController.new,
    );
