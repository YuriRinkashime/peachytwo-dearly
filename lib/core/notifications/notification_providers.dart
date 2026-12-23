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

  Future<CoupleNotification?> sendBoop({String? message}) async {
    final repo = ref.read(notificationRepositoryProvider);
    if (repo == null) return null;
    return repo.sendPartnerBoop(message: message);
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
