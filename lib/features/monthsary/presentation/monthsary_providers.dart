import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/storage/dearly_media_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../../pet/presentation/pet_providers.dart';
import '../data/monthsary_repository.dart';
import '../domain/monthsary_models.dart';

final monthsaryCurrentUserIdProvider = Provider<String?>((ref) {
  final session = ref.watch(coupleSessionProvider).asData?.value;
  return session?.profile?.id ?? ref.watch(currentUserProvider)?.id;
});

class MonthsaryEntriesController extends AsyncNotifier<List<MonthsaryEntry>> {
  @override
  Future<List<MonthsaryEntry>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(monthsaryRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToEntries(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    final entries = await repo.fetchEntries(coupleId);

    // Auto-create the upcoming month's entry from anniversary_date if missing.
    final couple = ref.read(coupleSessionProvider).asData?.value.couple;
    final anniversary = couple?.anniversaryDate;
    if (anniversary != null) {
      final upcoming = MonthsaryMath.nextMonthsary(anniversary);
      final hasUpcoming = entries.any(
        (e) => e.monthNumber == upcoming.monthNumber,
      );
      if (!hasUpcoming) {
        try {
          final created = await repo.ensureEntry(
            coupleId: coupleId,
            monthNumber: upcoming.monthNumber,
            targetDate: upcoming.targetDate,
          );
          return _mergeAndSort(entries, created);
        } catch (_) {
          // Return existing entries if auto-create fails offline.
        }
      }
    }

    return entries;
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <MonthsaryEntry>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId != null) {
        state = AsyncData(current.where((e) => e.id != oldId).toList());
      }
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      final updated = MonthsaryEntry.fromJson(payload.newRecord);
      state = AsyncData(_mergeAndSort(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(monthsaryRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchEntries(coupleId));
  }

  Future<MonthsaryEntry> ensureMonth({
    required int monthNumber,
    required DateTime targetDate,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(monthsaryRepositoryProvider);
    if (coupleId == null || repo == null) {
      throw StateError('Pair your couple space first.');
    }
    final existing = state.asData?.value
        .where((e) => e.monthNumber == monthNumber)
        .firstOrNull;
    if (existing != null) return existing;

    final created = await repo.ensureEntry(
      coupleId: coupleId,
      monthNumber: monthNumber,
      targetDate: targetDate,
    );
    final current = state.asData?.value ?? const <MonthsaryEntry>[];
    state = AsyncData(_mergeAndSort(current, created));
    return created;
  }

  Future<MonthsaryEntry> updateNotes({
    required String entryId,
    required String planSummary,
    required String ideasNotes,
  }) async {
    final repo = ref.read(monthsaryRepositoryProvider);
    if (repo == null) throw StateError('Supabase is not configured.');
    final updated = await repo.updateEntryNotes(
      entryId: entryId,
      planSummary: planSummary,
      ideasNotes: ideasNotes,
    );
    final current = state.asData?.value ?? const <MonthsaryEntry>[];
    state = AsyncData(_mergeAndSort(current, updated));
    return updated;
  }

  List<MonthsaryEntry> _mergeAndSort(
    List<MonthsaryEntry> list,
    MonthsaryEntry item,
  ) {
    final next = [
      item,
      for (final e in list)
        if (e.id != item.id && e.monthNumber != item.monthNumber) e,
    ]..sort((a, b) => b.monthNumber.compareTo(a.monthNumber));
    return next;
  }
}

final monthsaryEntriesProvider =
    AsyncNotifierProvider<MonthsaryEntriesController, List<MonthsaryEntry>>(
      MonthsaryEntriesController.new,
    );

class MonthsaryItemsController extends AsyncNotifier<List<MonthsaryItem>> {
  @override
  Future<List<MonthsaryItem>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(monthsaryRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToItems(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    final items = await repo.fetchItems(coupleId);
    final media = ref.read(dearlyMediaServiceProvider);
    if (media != null) {
      await media.prefetchSignedUrls([
        for (final i in items) i.storagePath,
      ]);
    }
    return items;
  }

  void _handleRealtime(PostgresChangePayload payload) {
    // Always reload through `get_monthsary_items_for_entry` so server-side
    // surprise masking and unlock metadata stay strictly authoritative.
    unawaited(refresh());
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(monthsaryRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() async {
      final items = await repo.fetchItems(coupleId);
      final media = ref.read(dearlyMediaServiceProvider);
      if (media != null) {
        await media.prefetchSignedUrls([
          for (final i in items) i.storagePath,
        ]);
      }
      return items;
    });
  }

  Future<MonthsaryItem> addGiftLink({
    required String entryId,
    required String title,
    required String url,
    String? note,
  }) => _addItem(
    entryId: entryId,
    itemType: MonthsaryItemType.giftLink,
    title: title,
    url: url,
    note: note,
  );

  Future<MonthsaryItem> addGiftSurprise({
    required String entryId,
    required MonthsaryItemType itemType,
    required String title,
    String? url,
    XFile? photoFile,
    String? note,
    bool isHiddenUntilDay = false,
  }) async {
    if (itemType == MonthsaryItemType.giftPhoto && photoFile != null) {
      final coupleId = ref.read(activeCoupleIdProvider);
      final media = ref.read(dearlyMediaServiceProvider);
      if (coupleId == null || media == null) {
        throw StateError('Media upload is unavailable right now.');
      }
      final storagePath = await media.uploadMonthsaryPhoto(
        coupleId: coupleId,
        entryId: entryId,
        file: photoFile,
      );
      try {
        return await _addItem(
          entryId: entryId,
          itemType: MonthsaryItemType.giftPhoto,
          title: title,
          storagePath: storagePath,
          note: note,
          isHiddenUntilDay: isHiddenUntilDay,
        );
      } catch (_) {
        unawaited(media.deleteObject(storagePath).catchError((_) {}));
        rethrow;
      }
    }
    return _addItem(
      entryId: entryId,
      itemType: itemType,
      title: title,
      url: url,
      note: note,
      isHiddenUntilDay: isHiddenUntilDay,
    );
  }

  Future<MonthsaryItem> addTodo({
    required String entryId,
    required String title,
  }) => _addItem(
    entryId: entryId,
    itemType: MonthsaryItemType.todo,
    title: title,
  );

  Future<MonthsaryItem> addIdea({
    required String entryId,
    required String title,
    String? note,
  }) => _addItem(
    entryId: entryId,
    itemType: MonthsaryItemType.idea,
    title: title,
    note: note,
  );

  Future<MonthsaryItem> addProofPhoto({
    required String entryId,
    required XFile file,
    required String title,
    String? note,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final media = ref.read(dearlyMediaServiceProvider);
    if (coupleId == null || media == null) {
      throw StateError('Media upload is unavailable right now.');
    }
    final storagePath = await media.uploadMonthsaryPhoto(
      coupleId: coupleId,
      entryId: entryId,
      file: file,
    );
    try {
      return await _addItem(
        entryId: entryId,
        itemType: MonthsaryItemType.proofPhoto,
        title: title.trim().isEmpty ? 'Monthsary Memory' : title.trim(),
        storagePath: storagePath,
        note: note,
      );
    } catch (_) {
      unawaited(media.deleteObject(storagePath).catchError((_) {}));
      rethrow;
    }
  }

  Future<MonthsaryItem> _addItem({
    required String entryId,
    required MonthsaryItemType itemType,
    required String title,
    String? url,
    String? storagePath,
    String? note,
    bool isHiddenUntilDay = false,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final userId = ref.read(monthsaryCurrentUserIdProvider);
    final repo = ref.read(monthsaryRepositoryProvider);
    if (coupleId == null || userId == null || repo == null) {
      throw StateError('Pair your couple space first.');
    }
    final created = await repo.addItem(
      entryId: entryId,
      coupleId: coupleId,
      createdBy: userId,
      itemType: itemType,
      title: title,
      url: url,
      storagePath: storagePath,
      note: note,
      isHiddenUntilDay: isHiddenUntilDay,
    );
    final current = state.asData?.value ?? const <MonthsaryItem>[];
    state = AsyncData(_mergeAndSort(current, created));
    return created;
  }

  Future<MonthsaryItem> revealEarly(MonthsaryItem item) async {
    final repo = ref.read(monthsaryRepositoryProvider);
    if (repo == null) {
      throw StateError('Supabase is not configured.');
    }
    final updated = await repo.revealItemEarly(item.id);
    final merged = item.copyWith(
      revealedEarlyAt: updated.revealedEarlyAt ?? DateTime.now().toUtc(),
      isLockedSurprise: false,
    );
    final current = state.asData?.value ?? const <MonthsaryItem>[];
    state = AsyncData(_mergeAndSort(current, merged));
    return merged;
  }

  Future<void> toggleTodo(MonthsaryItem item) async {
    final repo = ref.read(monthsaryRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <MonthsaryItem>[];
    final nextDone = !item.isDone;
    state = AsyncData(
      _mergeAndSort(previous, item.copyWith(isDone: nextDone)),
    );
    try {
      final saved = await repo.setTodoDone(itemId: item.id, isDone: nextDone);
      final latest = state.asData?.value ?? previous;
      state = AsyncData(_mergeAndSort(latest, saved));
      if (nextDone) {
        unawaited(
          ref
              .read(couplePetProvider.notifier)
              .awardTreats(amount: 1, reason: 'monthsary_task'),
        );
      }
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> deleteItem(MonthsaryItem item) async {
    final repo = ref.read(monthsaryRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <MonthsaryItem>[];
    state = AsyncData(previous.where((i) => i.id != item.id).toList());
    try {
      await repo.deleteItem(item.id);
      if (item.storagePath != null) {
        final media = ref.read(dearlyMediaServiceProvider);
        unawaited(media?.deleteObject(item.storagePath!).catchError((_) {}));
      }
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<MonthsaryItem> _mergeAndSort(
    List<MonthsaryItem> list,
    MonthsaryItem item,
  ) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next;
  }
}

final monthsaryItemsProvider =
    AsyncNotifierProvider<MonthsaryItemsController, List<MonthsaryItem>>(
      MonthsaryItemsController.new,
    );
