import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/notifications/notification_providers.dart';
import '../../../core/preferences/device_preferences_provider.dart';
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

    final pet = await repo.fetchPet(coupleId);
    _syncNotifications(pet);
    return pet;
  }

  void _syncNotifications(CouplePet? pet) {
    if (!ref.mounted) return;
    final prefs = ref.read(devicePreferencesProvider);
    unawaited(
      ref.read(notificationServiceProvider).syncPetCareNotifications(pet, prefs),
    );
  }

  void _handleRealtime(PostgresChangePayload payload) {
    if (payload.eventType == PostgresChangeEvent.delete) {
      state = const AsyncData(null);
      _syncNotifications(null);
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      final updated = CouplePet.fromJson(payload.newRecord);
      state = AsyncData(updated);
      _syncNotifications(updated);
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(petRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchPet(coupleId));
    _syncNotifications(state.asData?.value);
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
    _syncNotifications(saved);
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
      _syncNotifications(result.pet);
    }
    unawaited(ref.read(petDiaryProvider.notifier).refresh());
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

  Future<PetDecorResult> purchaseOrEquipDecor({
    required String kind,
    required String itemId,
  }) async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final result = await repo.purchaseOrEquipDecor(kind: kind, itemId: itemId);
    if (result.pet != null) {
      state = AsyncData(result.pet);
    }
    if (result.purchased) {
      unawaited(ref.read(petDiaryProvider.notifier).refresh());
    }
    return result;
  }

  Future<({bool ok, String? reason, CouplePet? pet})> startAdventure(
    PetAdventureDestination destination,
  ) async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final result = await repo.startAdventure(destination);
    if (result.pet != null) {
      state = AsyncData(result.pet);
      _syncNotifications(result.pet);
    }
    if (result.ok) {
      unawaited(ref.read(petDiaryProvider.notifier).refresh());
    }
    return result;
  }

  Future<PetAdventureClaimResult> claimAdventure() async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final result = await repo.claimAdventure();
    if (result.pet != null) {
      state = AsyncData(result.pet);
      _syncNotifications(result.pet);
    } else if (result.ok) {
      await refresh();
    }
    if (result.ok) {
      unawaited(ref.read(petDiaryProvider.notifier).refresh());
    }
    return result;
  }

  Future<PetMinigameResult> completeMinigame(int score) async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final result = await repo.completeMinigame(score.clamp(0, 100));
    if (result.pet != null) {
      state = AsyncData(result.pet);
      _syncNotifications(result.pet);
    }
    if (result.ok) {
      unawaited(ref.read(petDiaryProvider.notifier).refresh());
    }
    return result;
  }

  Future<PetDailyWishResult> claimDailyWish(PetDailyWish wish) async {
    final repo = ref.read(petRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final result = await repo.claimDailyWish(wish.dbValue);
    if (result.pet != null) {
      state = AsyncData(result.pet);
      _syncNotifications(result.pet);
    } else if (result.ok) {
      await refresh();
    }
    if (result.ok) {
      unawaited(ref.read(petDiaryProvider.notifier).refresh());
    }
    return result;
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

class PetDiaryController extends AsyncNotifier<List<PetDiaryEntry>> {
  @override
  Future<List<PetDiaryEntry>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(petRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToDiary(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchDiary(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <PetDiaryEntry>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId != null) {
        state = AsyncData(current.where((e) => e.id != oldId).toList());
      }
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      final item = PetDiaryEntry.fromJson(payload.newRecord);
      final next = [
        item,
        for (final existing in current)
          if (existing.id != item.id) existing,
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state = AsyncData(next.length > 25 ? next.sublist(0, 25) : next);
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(petRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchDiary(coupleId));
  }
}

final petDiaryProvider =
    AsyncNotifierProvider<PetDiaryController, List<PetDiaryEntry>>(
      PetDiaryController.new,
    );
