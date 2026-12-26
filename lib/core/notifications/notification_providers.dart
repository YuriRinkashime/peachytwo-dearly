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

/// Tracks whether the Flutter app is currently in the foreground (`resumed`).
class AppForegroundController extends Notifier<bool> {
  @override
  bool build() => true;

  void setForeground(bool inForeground) {
    state = inForeground;
    ref.read(notificationServiceProvider).isAppInForeground = inForeground;
    if (!inForeground) {
      ref.read(inAppNotificationBannerProvider.notifier).dismiss();
    }
  }
}

final isAppInForegroundProvider =
    NotifierProvider<AppForegroundController, bool>(
      AppForegroundController.new,
    );

/// Tracks the currently visible GoRouter path (e.g. `/home`, `/chat`, `/pet`).
class ActiveRouteController extends Notifier<String> {
  @override
  String build() => '/home';

  void setRoute(String path) {
    final normalized = path.trim().isEmpty ? '/home' : path.trim();
    if (state == normalized) return;
    state = normalized;
    ref.read(notificationServiceProvider).activeRoute = normalized;
  }
}

final activeRouteProvider = NotifierProvider<ActiveRouteController, String>(
  ActiveRouteController.new,
);

/// Holds the active live foreground in-app notification banner (if any).
class InAppNotificationBannerController extends Notifier<CoupleNotification?> {
  @override
  CoupleNotification? build() => null;

  void show(CoupleNotification notification) {
    state = notification;
  }

  void dismiss([String? notificationId]) {
    if (notificationId != null && state?.id != notificationId) return;
    state = null;
  }
}

final inAppNotificationBannerProvider =
    NotifierProvider<InAppNotificationBannerController, CoupleNotification?>(
      InAppNotificationBannerController.new,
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
      onInsert: (notification) => handleIncomingNotification(notification),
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

  /// Processes a newly inserted `couple_notifications` Realtime event using
  /// [NotificationDeliveryPolicy]:
  /// - Foreground + `/chat` + `'chat'` -> auto-reads & suppresses both banner & tray
  /// - Foreground -> in-app banner ONLY (never calls `flutter_local_notifications.show`)
  /// - Background -> system tray notification when enabled
  void handleIncomingNotification(CoupleNotification notification) {
    final current = state.asData?.value ?? const <CoupleNotification>[];
    if (current.any((n) => n.id == notification.id)) return;

    final inForeground = ref.read(isAppInForegroundProvider);
    final activeRoute = ref.read(activeRouteProvider);
    final prefs = ref.read(devicePreferencesProvider);
    final myUserId =
        ref.read(coupleSessionProvider).asData?.value.profile?.id ??
        ref.read(currentUserProvider)?.id;

    final autoReadChat =
        inForeground &&
        notification.type == CoupleNotificationType.chat &&
        NotificationDeliveryPolicy.isChatRoute(activeRoute);

    final stored = autoReadChat
        ? notification.copyWith(isRead: true)
        : notification;
    state = AsyncData([stored, ...current]);

    if (autoReadChat) {
      unawaited(markNotificationsReadByTypes(const [CoupleNotificationType.chat]));
      return;
    }

    final channel = NotificationDeliveryPolicy.decide(
      notification: notification,
      isAppInForeground: inForeground,
      activeRoute: activeRoute,
      notificationsEnabled: prefs.notificationsEnabled,
      currentUserId: myUserId,
    );

    switch (channel) {
      case IncomingNotificationChannel.inAppBanner:
        ref.read(inAppNotificationBannerProvider.notifier).show(notification);
      case IncomingNotificationChannel.systemTray:
        unawaited(
          ref
              .read(notificationServiceProvider)
              .showPartnerEventNotification(
                notification,
                enabled: prefs.notificationsEnabled,
                inForegroundOverride: false,
              ),
        );
      case IncomingNotificationChannel.suppress:
        break;
    }

    if (notification.type == CoupleNotificationType.unlinkCompleted) {
      unawaited(ref.read(coupleSessionProvider.notifier).refresh());
    }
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

  /// Marks all unread notifications of [types] as read both locally (updating
  /// the unread badge immediately) and on Supabase via `mark_notifications_read_by_type`.
  /// When [CoupleNotificationType.chat] is included, also cancels active
  /// Android chat system-tray notifications.
  Future<void> markNotificationsReadByTypes(
    List<CoupleNotificationType> types,
  ) async {
    if (types.isEmpty) return;
    final typeSet = types.toSet();
    final current = state.asData?.value;
    final chatIdsToCancel = <String>[];
    var changed = false;

    if (current != null) {
      final updated = <CoupleNotification>[];
      for (final item in current) {
        if (typeSet.contains(item.type)) {
          if (item.type == CoupleNotificationType.chat) {
            chatIdsToCancel.add(item.id);
          }
          if (!item.isRead) {
            changed = true;
            updated.add(item.copyWith(isRead: true));
            continue;
          }
        }
        updated.add(item);
      }
      if (changed) {
        state = AsyncData(updated);
      }
    }

    if (typeSet.contains(CoupleNotificationType.chat)) {
      unawaited(
        ref
            .read(notificationServiceProvider)
            .cancelActiveChatNotifications(notificationIds: chatIdsToCancel),
      );
    }

    final repo = ref.read(notificationRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.markNotificationsReadByType(
        types.map((t) => t.dbValue).toList(growable: false),
      );
    } catch (_) {
      // Best-effort server sync; next refresh reconciles.
    }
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
