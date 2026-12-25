import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../../pet/presentation/pet_providers.dart';
import '../data/dashboard_repository.dart';
import '../domain/dashboard_models.dart';

/// Active couple ID for dashboard queries, derived reactively from session.
final activeCoupleIdProvider = Provider<String?>((ref) {
  final session = ref.watch(coupleSessionProvider).asData?.value;
  return session?.couple?.id ?? session?.profile?.coupleId;
});

// -----------------------------------------------------------------------------
// 1. Live Mood & Status Pills Provider
// -----------------------------------------------------------------------------

class CoupleStatusesController extends AsyncNotifier<List<PartnerStatus>> {
  @override
  Future<List<PartnerStatus>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToStatuses(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchStatuses(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <PartnerStatus>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['user_id'] as String?;
      if (oldId == null) {
        unawaited(refresh());
        return;
      }
      state = AsyncData(current.where((s) => s.userId != oldId).toList());
      return;
    }

    if (payload.newRecord.isNotEmpty) {
      final updated = PartnerStatus.fromJson(payload.newRecord);
      state = AsyncData(_upsertInList(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchStatuses(coupleId));
  }

  Future<void> setMyStatus({
    required MoodPreset mood,
    String? statusNote,
    DateTime? statusExpiresAt,
    NowPlayingType? nowPlayingType,
    String? nowPlayingTitle,
    String? nowPlayingUrl,
  }) async {
    final userId = ref.read(currentUserProvider)?.id;
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (userId == null || coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final saved = await repo.upsertStatus(
      userId: userId,
      coupleId: coupleId,
      moodEmoji: mood.emoji,
      moodLabel: mood.label,
      statusNote: statusNote,
      statusExpiresAt: statusExpiresAt,
      nowPlayingType: nowPlayingType,
      nowPlayingTitle: nowPlayingTitle,
      nowPlayingUrl: nowPlayingUrl,
    );
    final current = state.asData?.value ?? const <PartnerStatus>[];
    state = AsyncData(_upsertInList(current, saved));
  }

  Future<void> reactToPartnerStatus({
    required PartnerStatus targetStatus,
    required String emoji,
  }) async {
    final repo = ref.read(dashboardRepositoryProvider);
    if (repo == null) return;
    final nextEmoji = targetStatus.partnerReaction == emoji ? null : emoji;
    final previous = state.asData?.value ?? const <PartnerStatus>[];
    final optimistic = nextEmoji == null
        ? targetStatus.copyWith(clearPartnerReaction: true)
        : targetStatus.copyWith(partnerReaction: nextEmoji);
    state = AsyncData(_upsertInList(previous, optimistic));

    try {
      final saved = await repo.reactToPartnerStatus(
        targetUserId: targetStatus.userId,
        reaction: nextEmoji,
      );
      final latest = state.asData?.value ?? previous;
      state = AsyncData(_upsertInList(latest, saved));
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<PartnerStatus> _upsertInList(
    List<PartnerStatus> list,
    PartnerStatus item,
  ) {
    final next = [
      item,
      for (final existing in list)
        if (existing.userId != item.userId) existing,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return next;
  }
}

final coupleStatusesProvider =
    AsyncNotifierProvider<CoupleStatusesController, List<PartnerStatus>>(
      CoupleStatusesController.new,
    );

// -----------------------------------------------------------------------------
// 2. Smart Couple-Type Countdowns Provider
// -----------------------------------------------------------------------------

class CoupleCountdownsController extends AsyncNotifier<List<CoupleCountdown>> {
  @override
  Future<List<CoupleCountdown>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToCountdowns(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchCountdowns(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <CoupleCountdown>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId == null) {
        unawaited(refresh());
        return;
      }
      state = AsyncData(current.where((c) => c.id != oldId).toList());
      return;
    }

    if (payload.newRecord.isNotEmpty) {
      final updated = CoupleCountdown.fromJson(payload.newRecord);
      state = AsyncData(_mergeAndSort(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchCountdowns(coupleId));
  }

  Future<void> addCountdown({
    required String title,
    required DateTime targetDate,
    required String iconEmoji,
    bool isPrimary = false,
  }) async {
    final userId = ref.read(currentUserProvider)?.id;
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (userId == null || coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final created = await repo.createCountdown(
      coupleId: coupleId,
      createdBy: userId,
      title: title,
      targetDate: targetDate,
      iconEmoji: iconEmoji,
      isPrimary: isPrimary,
    );
    final current = state.asData?.value ?? const <CoupleCountdown>[];
    final base = isPrimary
        ? current.map((c) => c.copyWith(isPrimary: false)).toList()
        : current;
    state = AsyncData(_mergeAndSort(base, created));
  }

  Future<void> editCountdown({
    required String id,
    required String title,
    required DateTime targetDate,
    required String iconEmoji,
    required bool isPrimary,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final updated = await repo.updateCountdown(
      id: id,
      coupleId: coupleId,
      title: title,
      targetDate: targetDate,
      iconEmoji: iconEmoji,
      isPrimary: isPrimary,
    );
    final current = state.asData?.value ?? const <CoupleCountdown>[];
    final base = isPrimary
        ? current.map((c) => c.copyWith(isPrimary: false)).toList()
        : current;
    state = AsyncData(_mergeAndSort(base, updated));
  }

  Future<void> removeCountdown(String id) async {
    final repo = ref.read(dashboardRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <CoupleCountdown>[];
    state = AsyncData(previous.where((c) => c.id != id).toList());
    try {
      await repo.deleteCountdown(id);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<CoupleCountdown> _mergeAndSort(
    List<CoupleCountdown> list,
    CoupleCountdown item,
  ) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) {
        if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
        return a.targetDate.compareTo(b.targetDate);
      });
    return next;
  }
}

final coupleCountdownsProvider =
    AsyncNotifierProvider<CoupleCountdownsController, List<CoupleCountdown>>(
      CoupleCountdownsController.new,
    );

// -----------------------------------------------------------------------------
// 3. Sticky Love Notes Provider
// -----------------------------------------------------------------------------

class LoveNotesController extends AsyncNotifier<List<LoveNote>> {
  @override
  Future<List<LoveNote>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToLoveNotes(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchLoveNotes(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <LoveNote>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId == null) {
        unawaited(refresh());
        return;
      }
      state = AsyncData(current.where((n) => n.id != oldId).toList());
      return;
    }

    if (payload.newRecord.isNotEmpty) {
      final updated = LoveNote.fromJson(payload.newRecord);
      state = AsyncData(_mergeAndSort(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchLoveNotes(coupleId));
  }

  Future<void> postNote({
    required String content,
    required LoveNoteTint paperTint,
  }) async {
    final userId = ref.read(currentUserProvider)?.id;
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (userId == null || coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final created = await repo.createLoveNote(
      coupleId: coupleId,
      authorId: userId,
      content: content,
      paperTint: paperTint,
    );
    final current = state.asData?.value ?? const <LoveNote>[];
    state = AsyncData(_mergeAndSort(current, created));
    unawaited(
      ref
          .read(couplePetProvider.notifier)
          .awardTreats(amount: 1, reason: 'love_note'),
    );
  }

  Future<void> toggleHeart(LoveNote note) async {
    final repo = ref.read(dashboardRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <LoveNote>[];
    final optimistic = note.copyWith(isHearted: !note.isHearted);
    state = AsyncData(_mergeAndSort(previous, optimistic));
    try {
      final saved = await repo.toggleLoveNoteHeart(
        id: note.id,
        isHearted: optimistic.isHearted,
      );
      final latest = state.asData?.value ?? previous;
      state = AsyncData(_mergeAndSort(latest, saved));
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> deleteNote(String id) async {
    final repo = ref.read(dashboardRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <LoveNote>[];
    state = AsyncData(previous.where((n) => n.id != id).toList());
    try {
      await repo.deleteLoveNote(id);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<LoveNote> _mergeAndSort(List<LoveNote> list, LoveNote item) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next.length > 20 ? next.sublist(0, 20) : next;
  }
}

final loveNotesProvider =
    AsyncNotifierProvider<LoveNotesController, List<LoveNote>>(
      LoveNotesController.new,
    );

// -----------------------------------------------------------------------------
// 4. Shared Quick-List Provider
// -----------------------------------------------------------------------------

class SharedListController extends AsyncNotifier<List<SharedListItem>> {
  @override
  Future<List<SharedListItem>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToSharedList(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    return repo.fetchSharedListItems(coupleId);
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <SharedListItem>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId == null) {
        unawaited(refresh());
        return;
      }
      state = AsyncData(current.where((i) => i.id != oldId).toList());
      return;
    }

    if (payload.newRecord.isNotEmpty) {
      final updated = SharedListItem.fromJson(payload.newRecord);
      state = AsyncData(_mergeAndSort(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchSharedListItems(coupleId));
  }

  Future<void> addItem({
    required String title,
    required SharedListCategory category,
  }) async {
    final userId = ref.read(currentUserProvider)?.id;
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (userId == null || coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final created = await repo.addSharedListItem(
      coupleId: coupleId,
      createdBy: userId,
      title: title,
      category: category,
    );
    final current = state.asData?.value ?? const <SharedListItem>[];
    state = AsyncData(_mergeAndSort(current, created));
  }

  Future<void> toggleItem(SharedListItem item) async {
    final userId = ref.read(currentUserProvider)?.id;
    final repo = ref.read(dashboardRepositoryProvider);
    if (repo == null) return;

    final nextDone = !item.isDone;
    final previous = state.asData?.value ?? const <SharedListItem>[];
    final optimistic = item.copyWith(
      isDone: nextDone,
      completedBy: nextDone ? userId : null,
      clearCompletedBy: !nextDone,
    );
    state = AsyncData(_mergeAndSort(previous, optimistic));

    try {
      final saved = await repo.toggleSharedListItem(
        id: item.id,
        isDone: nextDone,
        completedBy: nextDone ? userId : null,
      );
      final latest = state.asData?.value ?? previous;
      state = AsyncData(_mergeAndSort(latest, saved));
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> deleteItem(String id) async {
    final repo = ref.read(dashboardRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <SharedListItem>[];
    state = AsyncData(previous.where((i) => i.id != id).toList());
    try {
      await repo.deleteSharedListItem(id);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> clearCompleted() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(dashboardRepositoryProvider);
    if (coupleId == null || repo == null) return;
    final previous = state.asData?.value ?? const <SharedListItem>[];
    state = AsyncData(previous.where((i) => !i.isDone).toList());
    try {
      await repo.clearCompletedListItems(coupleId);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<SharedListItem> _mergeAndSort(
    List<SharedListItem> list,
    SharedListItem item,
  ) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) {
        if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
        return b.createdAt.compareTo(a.createdAt);
      });
    return next;
  }
}

final sharedListProvider =
    AsyncNotifierProvider<SharedListController, List<SharedListItem>>(
      SharedListController.new,
    );
