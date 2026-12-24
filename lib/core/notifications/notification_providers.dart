import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/onboarding/presentation/couple_state_provider.dart';
import '../preferences/device_preferences_provider.dart';
import 'notification_models.dart';
import 'notification_repository.dart';
import 'notification_service.dart';

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);

class CoupleNotificationsController
    extends AsyncNotifier<List<CoupleNotification>> {
  RealtimeChannel? _channel;

  @override
  Future<List<CoupleNotification>> build() async {
    final user = ref.watch(currentUserProvider);
    final coupleId = ref.watch(
      coupleSessionProvider.select((s) => s.asData?.value.couple?.id),
    );
    final repo = ref.watch(notificationRepositoryProvider);

    ref.onDispose(_detachChannel);

    if (user == null || coupleId == null || repo == null) {
      await _detachChannel();
      return const [];
    }

    _attachChannel(repo, user.id);
    return repo.fetchNotifications();
  }

  void _attachChannel(NotificationRepository repo, String userId) {
    unawaited(_detachChannel());
    _channel = repo.subscribeToNotifications(
      userId: userId,
      onInsert: (notification) {
        final current = state.asData?.value ?? const <CoupleNotification>[];
        if (current.any((n) => n.id == notification.id)) return;
        state = AsyncData([notification, ...current]);

        final prefs = ref.read(devicePreferencesProvider);
        unawaited(
          ref
              .read(notificationServiceProvider)
              .showPartnerEventNotification(
                notification,
                enabled: prefs.notificationsEnabled,
              ),
        );

        if (notification.type == CoupleNotificationType.unlinkCompleted) {
          unawaited(ref.read(coupleSessionProvider.notifier).refresh());
        }
      },
      onUpdate: (updated) {
        final current = state.asData?.value;
        if (current == null) return;
        state = AsyncData([
          for (final item in current)
            if (item.id == updated.id) updated else item,
        ]);
      },
      onDelete: (deletedId) {
        final current = state.asData?.value;
        if (current == null) return;
        state = AsyncData(
          current.where((item) => item.id != deletedId).toList(),
        );
      },
    );
  }

  Future<void> _detachChannel() async {
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      final repo = ref.read(notificationRepositoryProvider);
      try {
        await repo?.unsubscribeChannel(channel);
      } catch (_) {
        // Ignore cleanup errors on dispose.
      }
    }
  }

  Future<void> refresh() async {
    final user = ref.read(currentUserProvider);
    final coupleId = ref.read(coupleSessionProvider).asData?.value.couple?.id;
    final repo = ref.read(notificationRepositoryProvider);
    if (user == null || coupleId == null || repo == null) {
      state = const AsyncData([]);
      return;
    }
    state = await AsyncValue.guard(() => repo.fetchNotifications());
  }

  Future<void> markAsRead(String id) async {
    final current = state.asData?.value;
    if (current != null) {
      state = AsyncData([
        for (final item in current)
          if (item.id == id) item.copyWith(isRead: true) else item,
      ]);
    }
    final repo = ref.read(notificationRepositoryProvider);
    if (repo == null) return;
    await repo.markAsRead(id);
  }

  Future<void> markAllAsRead() async {
    final user = ref.read(currentUserProvider);
    final current = state.asData?.value;
    if (current != null) {
      state = AsyncData([
        for (final item in current) item.copyWith(isRead: true),
      ]);
    }
    final repo = ref.read(notificationRepositoryProvider);
    if (user == null || repo == null) return;
    await repo.markAllAsRead(user.id);
  }

  Future<int> clearReadNotifications() async {
    final previous = state.asData?.value;
    if (previous != null) {
      state = AsyncData(previous.where((item) => !item.isRead).toList());
    }
    final repo = ref.read(notificationRepositoryProvider);
    if (repo == null) {
      return previous == null ? 0 : previous.where((i) => i.isRead).length;
    }
    try {
      return await repo.clearReadNotifications();
    } catch (_) {
      if (previous != null) {
        state = AsyncData(previous);
      }
      rethrow;
    }
  }

  Future<BoopSendResult?> sendBoop({String? message}) async {
    final repo = ref.read(notificationRepositoryProvider);
    if (repo == null) return null;
    final result = await repo.sendPartnerBoop(message: message);
    if (result.retryAfterSeconds > 0) {
      ref
          .read(boopCooldownProvider.notifier)
          .startCooldownSeconds(result.retryAfterSeconds);
    }
    return result;
  }
}

final coupleNotificationsProvider =
    AsyncNotifierProvider<
      CoupleNotificationsController,
      List<CoupleNotification>
    >(CoupleNotificationsController.new);

final unreadNotificationCountProvider = Provider<int>((ref) {
  final list =
      ref.watch(coupleNotificationsProvider).asData?.value ??
      const <CoupleNotification>[];
  return list.where((n) => !n.isRead).length;
});

/// Tracks remaining seconds in the 5-minute Boop anti-spam cooldown.
class BoopCooldownController extends Notifier<int> {
  Timer? _timer;
  DateTime? _cooldownUntil;

  @override
  int build() {
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
    });

    final storedUntil = ref.read(devicePreferencesProvider).boopCooldownUntil;
    _cooldownUntil = storedUntil;
    final initial = BoopCooldownMath.remainingSeconds(storedUntil);
    if (initial > 0) {
      _ensureTicker();
    } else if (storedUntil != null) {
      unawaited(
        ref.read(devicePreferencesProvider.notifier).setBoopCooldownUntil(null),
      );
    }

    // Best-effort sync with server cooldown when signed in.
    try {
      final repo = ref.watch(notificationRepositoryProvider);
      final user = ref.watch(currentUserProvider);
      if (repo != null && user != null) {
        unawaited(_syncFromServer(repo));
      }
    } catch (_) {
      // Safe fallback when Supabase is not initialized (e.g. offline/tests).
    }

    return initial;
  }

  Future<void> _syncFromServer(NotificationRepository repo) async {
    try {
      final serverSeconds = await repo.fetchBoopCooldownSeconds();
      if (!ref.mounted) return;
      if (serverSeconds > state) {
        startCooldownSeconds(serverSeconds);
      }
    } catch (_) {
      // Fall back silently to local timer.
    }
  }

  void startCooldownSeconds(int seconds) {
    final clamped = seconds.clamp(0, BoopCooldownMath.cooldownSeconds);
    if (clamped <= 0) {
      clear();
      return;
    }
    _cooldownUntil = DateTime.now().toUtc().add(Duration(seconds: clamped));
    state = clamped;
    unawaited(
      ref
          .read(devicePreferencesProvider.notifier)
          .setBoopCooldownUntil(_cooldownUntil),
    );
    _ensureTicker();
  }

  void clear() {
    _timer?.cancel();
    _timer = null;
    _cooldownUntil = null;
    state = 0;
    unawaited(
      ref.read(devicePreferencesProvider.notifier).setBoopCooldownUntil(null),
    );
  }

  void _ensureTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!ref.mounted) {
        _timer?.cancel();
        return;
      }
      final next = BoopCooldownMath.remainingSeconds(_cooldownUntil);
      if (next <= 0) {
        clear();
      } else if (next != state) {
        state = next;
      }
    });
  }
}

final boopCooldownProvider = NotifierProvider<BoopCooldownController, int>(
  BoopCooldownController.new,
);
