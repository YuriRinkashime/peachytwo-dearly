import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/notifications/notification_models.dart';
import '../../../core/notifications/notification_providers.dart';
import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/storage/dearly_media_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../../pet/presentation/pet_providers.dart';
import '../data/goals_repository.dart';
import '../domain/goals_models.dart';

final goalsCurrentUserIdProvider = Provider<String?>((ref) {
  final session = ref.watch(coupleSessionProvider).asData?.value;
  return session?.profile?.id ?? ref.watch(currentUserProvider)?.id;
});

// =============================================================================
// 1. Bucket List Provider
// =============================================================================

class BucketItemsController extends AsyncNotifier<List<BucketItem>> {
  @override
  Future<List<BucketItem>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(goalsRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToBucketItems(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    final items = await repo.fetchBucketItems(coupleId);
    final media = ref.read(dearlyMediaServiceProvider);
    if (media != null) {
      unawaited(media.prefetchSignedUrls(items.map((i) => i.proofPhotoPath)));
    }
    return items;
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <BucketItem>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId != null) {
        state = AsyncData(current.where((i) => i.id != oldId).toList());
      } else {
        unawaited(refresh());
      }
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      final item = BucketItem.fromJson(payload.newRecord);
      state = AsyncData(_upsert(current, item));
      if (item.hasProofPhoto) {
        unawaited(
          ref
              .read(dearlyMediaServiceProvider)
              ?.prefetchSignedUrls([item.proofPhotoPath]),
        );
      }
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(goalsRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() async {
      final items = await repo.fetchBucketItems(coupleId);
      final media = ref.read(dearlyMediaServiceProvider);
      if (media != null) {
        unawaited(media.prefetchSignedUrls(items.map((i) => i.proofPhotoPath)));
      }
      return items;
    });
  }

  Future<BucketItem> addItem({
    required String title,
    required BucketCategory category,
    String notes = '',
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final userId = ref.read(goalsCurrentUserIdProvider);
    final repo = ref.read(goalsRepositoryProvider);
    if (coupleId == null || userId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final saved = await repo.createBucketItem(
      coupleId: coupleId,
      createdBy: userId,
      title: title,
      category: category,
      notes: notes,
    );
    final current = state.asData?.value ?? const <BucketItem>[];
    state = AsyncData(_upsert(current, saved));
    return saved;
  }

  Future<BucketItem> editItem({
    required BucketItem item,
    required String title,
    required BucketCategory category,
    required String notes,
  }) async {
    final repo = ref.read(goalsRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final saved = await repo.updateBucketItem(
      itemId: item.id,
      title: title,
      category: category,
      notes: notes,
    );
    final current = state.asData?.value ?? const <BucketItem>[];
    state = AsyncData(_upsert(current, saved));
    return saved;
  }

  Future<BucketItem> setCompletion({
    required BucketItem item,
    required bool completed,
    XFile? proofPhotoFile,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(goalsRepositoryProvider);
    if (coupleId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    String? uploadedPath;
    final media = ref.read(dearlyMediaServiceProvider);
    if (proofPhotoFile != null) {
      if (media == null) {
        throw StateError('Photo uploads are unavailable right now.');
      }
      uploadedPath = await media.uploadGoalProofPhoto(
        coupleId: coupleId,
        file: proofPhotoFile,
      );
    }

    try {
      final saved = await repo.updateBucketItem(
        itemId: item.id,
        isCompleted: completed,
        completedAt: completed ? DateTime.now().toUtc() : null,
        clearCompletedAt: !completed,
        proofPhotoPath: uploadedPath,
      );
      final current = state.asData?.value ?? const <BucketItem>[];
      state = AsyncData(_upsert(current, saved));
      if (uploadedPath != null && media != null) {
        unawaited(media.prefetchSignedUrls([uploadedPath]));
      }
      if (completed && !item.isCompleted) {
        unawaited(
          ref
              .read(couplePetProvider.notifier)
              .awardTreats(amount: 1, reason: 'bucket_completed'),
        );
      }
      return saved;
    } catch (_) {
      if (uploadedPath != null && media != null) {
        unawaited(media.deleteObject(uploadedPath).catchError((_) {}));
      }
      rethrow;
    }
  }

  Future<BucketItem> attachProofPhoto({
    required BucketItem item,
    required XFile proofPhotoFile,
  }) async {
    return setCompletion(
      item: item,
      completed: true,
      proofPhotoFile: proofPhotoFile,
    );
  }

  Future<void> deleteItem(BucketItem item) async {
    final repo = ref.read(goalsRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <BucketItem>[];
    state = AsyncData(previous.where((i) => i.id != item.id).toList());
    try {
      await repo.deleteBucketItem(item.id);
      if (item.hasProofPhoto) {
        final media = ref.read(dearlyMediaServiceProvider);
        unawaited(media?.deleteObject(item.proofPhotoPath!).catchError((_) {}));
      }
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<BucketItem> _upsert(List<BucketItem> list, BucketItem item) {
    return BucketListLogic.filterAndSort([
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]);
  }
}

final bucketItemsProvider =
    AsyncNotifierProvider<BucketItemsController, List<BucketItem>>(
      BucketItemsController.new,
    );

// =============================================================================
// 2. Date Fund Savings Jars Provider
// =============================================================================

@immutable
class SavingsHubState {
  const SavingsHubState({
    this.jars = const [],
    this.logs = const [],
  });

  final List<SavingsJar> jars;
  final List<SavingsLog> logs;

  List<SavingsLog> logsForJar(String jarId) =>
      logs.where((l) => l.jarId == jarId).toList();

  SavingsHubState copyWith({
    List<SavingsJar>? jars,
    List<SavingsLog>? logs,
  }) {
    return SavingsHubState(
      jars: jars ?? this.jars,
      logs: logs ?? this.logs,
    );
  }
}

class SavingsJarsController extends AsyncNotifier<SavingsHubState> {
  @override
  Future<SavingsHubState> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(goalsRepositoryProvider);
    if (coupleId == null || repo == null) return const SavingsHubState();

    final channel = repo.subscribeToSavings(
      coupleId: coupleId,
      onJarEvent: _handleJarRealtime,
      onLogEvent: _handleLogRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    final results = await Future.wait([
      repo.fetchSavingsJars(coupleId),
      repo.fetchSavingsLogs(coupleId),
    ]);
    return SavingsHubState(
      jars: results[0] as List<SavingsJar>,
      logs: results[1] as List<SavingsLog>,
    );
  }

  void _handleJarRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const SavingsHubState();
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId != null) {
        state = AsyncData(
          current.copyWith(
            jars: current.jars.where((j) => j.id != oldId).toList(),
            logs: current.logs.where((l) => l.jarId != oldId).toList(),
          ),
        );
      }
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      final jar = SavingsJar.fromJson(payload.newRecord);
      state = AsyncData(
        current.copyWith(jars: _upsertJar(current.jars, jar)),
      );
    }
  }

  void _handleLogRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const SavingsHubState();
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId != null) {
        state = AsyncData(
          current.copyWith(
            logs: current.logs.where((l) => l.id != oldId).toList(),
          ),
        );
      }
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      final log = SavingsLog.fromJson(payload.newRecord);
      state = AsyncData(
        current.copyWith(logs: _upsertLog(current.logs, log)),
      );
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(goalsRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() async {
      final results = await Future.wait([
        repo.fetchSavingsJars(coupleId),
        repo.fetchSavingsLogs(coupleId),
      ]);
      return SavingsHubState(
        jars: results[0] as List<SavingsJar>,
        logs: results[1] as List<SavingsLog>,
      );
    });
  }

  Future<SavingsJar> createJar({
    required String title,
    required String emoji,
    required String currency,
    required double targetAmount,
    DateTime? targetDate,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final userId = ref.read(goalsCurrentUserIdProvider);
    final repo = ref.read(goalsRepositoryProvider);
    if (coupleId == null || userId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final saved = await repo.createSavingsJar(
      coupleId: coupleId,
      createdBy: userId,
      title: title,
      emoji: emoji,
      currency: currency,
      targetAmount: targetAmount,
      targetDate: targetDate,
    );
    final current = state.asData?.value ?? const SavingsHubState();
    state = AsyncData(
      current.copyWith(jars: _upsertJar(current.jars, saved)),
    );
    return saved;
  }

  Future<SavingsJar> editJar({
    required String jarId,
    required String title,
    required String emoji,
    required String currency,
    required double targetAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
  }) async {
    final repo = ref.read(goalsRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final saved = await repo.updateSavingsJar(
      jarId: jarId,
      title: title,
      emoji: emoji,
      currency: currency,
      targetAmount: targetAmount,
      targetDate: targetDate,
      clearTargetDate: clearTargetDate,
    );
    final current = state.asData?.value ?? const SavingsHubState();
    state = AsyncData(
      current.copyWith(jars: _upsertJar(current.jars, saved)),
    );
    return saved;
  }

  Future<void> deleteJar(String jarId) async {
    final repo = ref.read(goalsRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const SavingsHubState();
    state = AsyncData(
      previous.copyWith(
        jars: previous.jars.where((j) => j.id != jarId).toList(),
        logs: previous.logs.where((l) => l.jarId != jarId).toList(),
      ),
    );
    try {
      await repo.deleteSavingsJar(jarId);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<SavingsContributionResult> logContribution({
    required String jarId,
    required double amount,
    String? note,
  }) async {
    final repo = ref.read(goalsRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final result = await repo.logSavingsContribution(
      jarId: jarId,
      amount: amount,
      note: note,
    );
    final current = state.asData?.value ?? const SavingsHubState();
    state = AsyncData(
      current.copyWith(
        jars: _upsertJar(current.jars, result.jar),
        logs: _upsertLog(current.logs, result.log),
      ),
    );
    if (result.treatsAwarded > 0 && ref.mounted) {
      ref.read(treatAwardsProvider.notifier).earned();
      unawaited(ref.read(couplePetProvider.notifier).refresh());
    }
    return result;
  }

  List<SavingsJar> _upsertJar(List<SavingsJar> list, SavingsJar item) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next;
  }

  List<SavingsLog> _upsertLog(List<SavingsLog> list, SavingsLog item) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next.length > 150 ? next.sublist(0, 150) : next;
  }
}

final savingsJarsProvider =
    AsyncNotifierProvider<SavingsJarsController, SavingsHubState>(
      SavingsJarsController.new,
    );

// =============================================================================
// 3. Open-When Time Capsules Provider
// =============================================================================

class TimeCapsulesController extends AsyncNotifier<List<TimeCapsule>> {
  @override
  Future<List<TimeCapsule>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(goalsRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToTimeCapsules(
      coupleId: coupleId,
      onEvent: (_) => unawaited(refresh()),
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    // Also refresh masked list when a new 'capsule' notification arrives from partner.
    ref.listen<AsyncValue<List<CoupleNotification>>>(
      coupleNotificationsProvider,
      (prev, next) {
        final prevIds = (prev?.asData?.value ?? const [])
            .where((n) => n.type == CoupleNotificationType.capsule)
            .map((n) => n.id)
            .toSet();
        final nextList = next.asData?.value ?? const [];
        final hasNewCapsuleNotif = nextList.any(
          (n) =>
              n.type == CoupleNotificationType.capsule &&
              !prevIds.contains(n.id),
        );
        if (hasNewCapsuleNotif) {
          unawaited(refresh());
        }
      },
    );

    final capsules = await repo.fetchTimeCapsules();
    _syncRemindersAndMedia(capsules);
    return capsules;
  }

  void _syncRemindersAndMedia(List<TimeCapsule> capsules) {
    if (!ref.mounted) return;
    final prefs = ref.read(devicePreferencesProvider);
    unawaited(
      ref.read(notificationServiceProvider).syncCapsuleUnlockReminders(
            capsules: capsules,
            quietStartHour: prefs.quietStartHour,
            quietEndHour: prefs.quietEndHour,
            enabled: prefs.notificationsEnabled,
          ),
    );
    final media = ref.read(dearlyMediaServiceProvider);
    if (media != null) {
      unawaited(media.prefetchSignedUrls(capsules.map((c) => c.photoPath)));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(goalsRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchTimeCapsules());
    final list = state.asData?.value;
    if (list != null) {
      _syncRemindersAndMedia(list);
    }
  }

  Future<TimeCapsule> createCapsule({
    required String title,
    required String occasionLabel,
    required String messageBody,
    XFile? photoFile,
    required DateTime unlockAt,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final userId = ref.read(goalsCurrentUserIdProvider);
    final repo = ref.read(goalsRepositoryProvider);
    if (coupleId == null || userId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    String? uploadedPath;
    final media = ref.read(dearlyMediaServiceProvider);
    if (photoFile != null) {
      if (media == null) {
        throw StateError('Photo uploads are unavailable right now.');
      }
      uploadedPath = await media.uploadCapsulePhoto(
        coupleId: coupleId,
        file: photoFile,
      );
    }

    try {
      final saved = await repo.createTimeCapsule(
        coupleId: coupleId,
        authorId: userId,
        title: title,
        occasionLabel: occasionLabel,
        messageBody: messageBody,
        photoPath: uploadedPath,
        unlockAt: unlockAt,
      );
      final current = state.asData?.value ?? const <TimeCapsule>[];
      final next = [
        saved,
        for (final existing in current)
          if (existing.id != saved.id) existing,
      ]..sort((a, b) => a.unlockAt.compareTo(b.unlockAt));
      state = AsyncData(next);
      _syncRemindersAndMedia(next);
      return saved;
    } catch (_) {
      if (uploadedPath != null && media != null) {
        unawaited(media.deleteObject(uploadedPath).catchError((_) {}));
      }
      rethrow;
    }
  }

  Future<TimeCapsule> openCapsule(String capsuleId) async {
    final repo = ref.read(goalsRepositoryProvider);
    if (repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }
    final opened = await repo.openTimeCapsule(capsuleId);
    final current = state.asData?.value ?? const <TimeCapsule>[];
    final next = [
      opened,
      for (final existing in current)
        if (existing.id != opened.id) existing,
    ]..sort((a, b) => a.unlockAt.compareTo(b.unlockAt));
    state = AsyncData(next);
    _syncRemindersAndMedia(next);
    return opened;
  }

  Future<void> deleteCapsule(TimeCapsule capsule) async {
    final repo = ref.read(goalsRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <TimeCapsule>[];
    final next = previous.where((c) => c.id != capsule.id).toList();
    state = AsyncData(next);
    try {
      await repo.deleteTimeCapsule(capsule.id);
      if (capsule.photoPath != null) {
        final media = ref.read(dearlyMediaServiceProvider);
        unawaited(media?.deleteObject(capsule.photoPath!).catchError((_) {}));
      }
      _syncRemindersAndMedia(next);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }
}

final timeCapsulesProvider =
    AsyncNotifierProvider<TimeCapsulesController, List<TimeCapsule>>(
      TimeCapsulesController.new,
    );
