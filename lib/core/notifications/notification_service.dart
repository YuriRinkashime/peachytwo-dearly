import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/goals/domain/goals_models.dart';
import '../../features/monthsary/domain/monthsary_models.dart';
import '../../features/pet/domain/pet_models.dart';
import '../preferences/device_preferences.dart';
import 'notification_models.dart';
import 'sweet_nudge_scheduler.dart';

/// Delivery channel chosen for an incoming Realtime `couple_notifications` row.
enum IncomingNotificationChannel { suppress, inAppBanner, systemTray }

/// Pure foreground/background routing policy for incoming partner notifications.
///
/// Guarantees that system tray notifications (`flutter_local_notifications.show`)
/// are NEVER fired while the app is in the foreground, and suppresses even the
/// in-app banner for incoming chat messages while the user is already on `/chat`.
abstract final class NotificationDeliveryPolicy {
  static bool isChatRoute(String route) {
    final normalized = route.trim();
    return normalized == '/chat' || normalized.startsWith('/chat?');
  }

  static IncomingNotificationChannel decide({
    required CoupleNotification notification,
    required bool isAppInForeground,
    required String activeRoute,
    required bool notificationsEnabled,
    String? currentUserId,
  }) {
    if (notification.isRead) return IncomingNotificationChannel.suppress;
    if (currentUserId != null && notification.senderId == currentUserId) {
      return IncomingNotificationChannel.suppress;
    }
    if (notification.type == CoupleNotificationType.unlinkCompleted) {
      return IncomingNotificationChannel.suppress;
    }

    if (isAppInForeground) {
      if (notification.type == CoupleNotificationType.chat &&
          isChatRoute(activeRoute)) {
        return IncomingNotificationChannel.suppress;
      }
      return IncomingNotificationChannel.inAppBanner;
    }

    if (!notificationsEnabled) {
      return IncomingNotificationChannel.suppress;
    }
    return IncomingNotificationChannel.systemTray;
  }
}

/// Safe Android-first wrapper around `flutter_local_notifications`.
///
/// Gracefully no-ops in widget tests or unsupported environments so UI tests
/// and non-Android hosts never crash on missing platform channels.
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    this.isAndroidOverride,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _nudgesChannelId = 'dearly_sweet_nudges';
  static const _nudgesChannelName = 'Sweet Nudges';
  static const _nudgesChannelDesc =
      'Warm, gentle couple reminders scheduled locally on your device.';

  static const _partnerChannelId = 'dearly_partner_events';
  static const _partnerChannelName = 'Partner Activity';
  static const _partnerChannelDesc =
      'Boops, mood check-ins, chat messages, comments, and couple updates.';

  static const _monthsaryChannelId = 'dearly_monthsary_reminders';
  static const _monthsaryChannelName = 'Monthsary Reminders';
  static const _monthsaryChannelDesc =
      'Sweet countdown reminders 3 days before, 1 day before, and on your Monthsary.';

  static const _petChannelId = 'dearly_pet_care';
  static const _petChannelName = 'Living Pet Care';
  static const _petChannelDesc =
      'Gentle reminders when your shared pet is hungry, sleepy, or returns from an adventure.';

  static const _capsuleChannelId = 'dearly_capsule_unlocks';
  static const _capsuleChannelName = 'Time Capsule Unlocks';
  static const _capsuleChannelDesc =
      'Sweet unlock-day reminders when your sealed Open-When Time Capsules are ready to read.';

  final FlutterLocalNotificationsPlugin _plugin;
  final bool? isAndroidOverride;
  bool _initialized = false;
  bool _tzInitialized = false;
  bool isAppInForeground = true;
  String activeRoute = '/home';
  final Set<int> _activeChatNotificationIds = <int>{};
  void Function(String? payload)? _onNotificationTap;

  bool get _isAndroid => isAndroidOverride ?? (!kIsWeb && Platform.isAndroid);

  /// Stable Android notification ID derived from a `couple_notifications` row ID.
  static int partnerNotificationNumericId(String notificationId) =>
      2000 + (notificationId.hashCode.abs() % 50000);

  @visibleForTesting
  Set<int> get activeChatNotificationIds =>
      Set<int>.unmodifiable(_activeChatNotificationIds);

  bool get supportsRuntimePermissionPrompt => _isAndroid;

  Future<bool> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    if (onNotificationTap != null) {
      _onNotificationTap = onNotificationTap;
    }
    if (_initialized) return true;
    await _ensureTimezoneInitialized();
    if (!_isAndroid) {
      _initialized = true;
      return true;
    }

    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      await _plugin.initialize(
        settings: const InitializationSettings(android: androidSettings),
        onDidReceiveNotificationResponse: (response) {
          _onNotificationTap?.call(response.payload);
        },
      );
      _initialized = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Checks if the app was cold-started by tapping an Android notification and
  /// returns its raw payload string if so.
  Future<String?> getLaunchNotificationPayload() async {
    if (!_isAndroid) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        return details?.notificationResponse?.payload;
      }
    } catch (_) {
      // Safe no-op in tests/unsupported environments.
    }
    return null;
  }

  Future<void> _ensureTimezoneInitialized() async {
    if (_tzInitialized) return;
    try {
      tz_data.initializeTimeZones();
      if (_isAndroid) {
        final tzInfo = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
      } else {
        tz.setLocalLocation(tz.UTC);
      }
    } catch (_) {
      try {
        tz.setLocalLocation(tz.UTC);
      } catch (_) {
        // Ignore if timezone database is unavailable.
      }
    }
    _tzInitialized = true;
  }

  /// Requests Android 13+ notification permission politely when the user opts
  /// in from Settings. Never call automatically on first launch.
  Future<bool> requestPermission() async {
    await initialize();
    if (!_isAndroid) return true;
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await androidPlugin?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> areNotificationsEnabled() async {
    if (!_isAndroid) return false;
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await androidPlugin?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelAllNudges() async {
    if (!_isAndroid) return;
    await initialize();
    for (var i = 0; i < SweetNudgeScheduler.maxScheduledNudges; i++) {
      try {
        await _plugin.cancel(id: SweetNudgeScheduler.baseNotificationId + i);
      } catch (_) {
        // Ignore individual cancellation failures.
      }
    }
  }

  Future<List<ScheduledNudge>> scheduleSweetNudges({
    required NudgeFrequency frequency,
    required int quietStartHour,
    required int quietEndHour,
    bool enabled = true,
  }) async {
    await cancelAllNudges();
    if (!enabled || frequency == NudgeFrequency.off) {
      return const [];
    }

    final nudges = SweetNudgeScheduler.planUpcomingNudges(
      now: DateTime.now(),
      frequency: frequency,
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
    );

    if (!_isAndroid || nudges.isEmpty) {
      return nudges;
    }

    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _nudgesChannelId,
        _nudgesChannelName,
        channelDescription: _nudgesChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );

    for (final nudge in nudges) {
      try {
        final scheduledTz = tz.TZDateTime.from(nudge.scheduledAt, tz.local);
        await _plugin.zonedSchedule(
          id: nudge.id,
          title: nudge.title,
          body: nudge.body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: jsonEncode({'route': '/home', 'type': 'system'}),
        );
      } catch (_) {
        // Ignore scheduling error in unsupported/test environments.
      }
    }
    return nudges;
  }

  Future<void> cancelMonthsaryReminders() async {
    if (!_isAndroid) return;
    await initialize();
    for (var i = 0; i < MonthsaryMath.maxMonthsaryReminders; i++) {
      try {
        await _plugin.cancel(
          id: MonthsaryMath.reminderBaseNotificationId + i,
        );
      } catch (_) {
        // Ignore individual cancellation failures.
      }
    }
  }

  Future<List<MonthsaryReminderPlan>> scheduleMonthsaryReminders({
    required DateTime? anniversaryDate,
    required bool celebrateMonthsary,
    required int quietStartHour,
    required int quietEndHour,
    bool enabled = true,
  }) async {
    await cancelMonthsaryReminders();
    if (!enabled || !celebrateMonthsary || anniversaryDate == null) {
      return const [];
    }

    final plans = MonthsaryMath.planReminders(
      anniversaryDate: anniversaryDate,
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
    );
    if (!_isAndroid || plans.isEmpty) return plans;

    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _monthsaryChannelId,
        _monthsaryChannelName,
        channelDescription: _monthsaryChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    for (final plan in plans) {
      try {
        final scheduledTz = tz.TZDateTime.from(plan.scheduledAt, tz.local);
        await _plugin.zonedSchedule(
          id: plan.id,
          title: plan.title,
          body: plan.body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: jsonEncode({'route': '/monthsary', 'type': 'system'}),
        );
      } catch (_) {
        // Safe no-op in unsupported/test environments.
      }
    }
    return plans;
  }

  Future<void> cancelPetCareNotifications() async {
    if (!_isAndroid) return;
    await initialize();
    for (var i = 0; i < PetCareNotificationPlanner.maxPetNotifications; i++) {
      try {
        await _plugin.cancel(
          id: PetCareNotificationPlanner.baseNotificationId + i,
        );
      } catch (_) {
        // Ignore individual cancellation failures.
      }
    }
  }

  Future<List<PlannedPetNotification>> syncPetCareNotifications(
    CouplePet? pet,
    DevicePreferences prefs, {
    DateTime? now,
  }) async {
    await cancelPetCareNotifications();
    if (pet == null ||
        !prefs.notificationsEnabled ||
        !prefs.petRemindersEnabled) {
      return const [];
    }

    final plans = PetCareNotificationPlanner.plan(
      pet: pet,
      prefs: prefs,
      now: now,
    );
    if (!_isAndroid || plans.isEmpty) {
      return plans;
    }

    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _petChannelId,
        _petChannelName,
        channelDescription: _petChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );

    for (final plan in plans) {
      try {
        final scheduledTz = tz.TZDateTime.from(plan.scheduledAt, tz.local);
        await _plugin.zonedSchedule(
          id: plan.id,
          title: plan.title,
          body: plan.body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: jsonEncode({'route': '/pet', 'type': 'pet_care'}),
        );
      } catch (_) {
        // Safe no-op in unsupported/test environments.
      }
    }
    return plans;
  }

  Future<void> cancelCapsuleUnlockReminders() async {
    if (!_isAndroid) return;
    await initialize();
    for (var i = 0; i < TimeCapsuleLogic.maxCapsuleReminders; i++) {
      try {
        await _plugin.cancel(id: TimeCapsuleLogic.baseNotificationId + i);
      } catch (_) {
        // Ignore individual cancellation failures.
      }
    }
  }

  Future<List<PlannedCapsuleReminder>> syncCapsuleUnlockReminders({
    required List<TimeCapsule> capsules,
    required int quietStartHour,
    required int quietEndHour,
    bool enabled = true,
    DateTime? now,
  }) async {
    await cancelCapsuleUnlockReminders();
    if (!enabled || capsules.isEmpty) {
      return const [];
    }

    final plans = TimeCapsuleLogic.planUnlockReminders(
      capsules: capsules,
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
      now: now,
    );
    if (!_isAndroid || plans.isEmpty) {
      return plans;
    }

    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _capsuleChannelId,
        _capsuleChannelName,
        channelDescription: _capsuleChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    for (final plan in plans) {
      try {
        final scheduledTz = tz.TZDateTime.from(plan.scheduledAt, tz.local);
        await _plugin.zonedSchedule(
          id: plan.id,
          title: plan.title,
          body: plan.body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: jsonEncode({
            'route': '/goals',
            'tab': 'capsules',
            'type': 'capsule',
            'capsule_id': plan.capsuleId,
          }),
        );
      } catch (_) {
        // Safe no-op in unsupported/test environments.
      }
    }
    return plans;
  }

  Future<SweetNudgeMessage> showTestNudge() async {
    final msg =
        kSweetNudgeMessages[Random().nextInt(kSweetNudgeMessages.length)];
    if (!_isAndroid) return msg;
    await initialize();
    try {
      await _plugin.show(
        id: 999,
        title: msg.title,
        body: msg.body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _nudgesChannelId,
            _nudgesChannelName,
            channelDescription: _nudgesChannelDesc,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: jsonEncode({'route': '/home', 'type': 'system'}),
      );
    } catch (_) {
      // Safe no-op in tests.
    }
    return msg;
  }

  Future<bool> showPartnerEventNotification(
    CoupleNotification notification, {
    required bool enabled,
    bool? inForegroundOverride,
  }) async {
    final inForeground = inForegroundOverride ?? isAppInForeground;
    // Strict foreground split: NEVER show an Android system tray alert
    // while the app is open in the foreground.
    if (inForeground || !enabled || !_isAndroid) return false;
    await initialize();
    try {
      final numericId = partnerNotificationNumericId(notification.id);
      if (notification.type == CoupleNotificationType.chat) {
        _activeChatNotificationIds.add(numericId);
      }
      await _plugin.show(
        id: numericId,
        title: notification.title,
        body: notification.body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _partnerChannelId,
            _partnerChannelName,
            channelDescription: _partnerChannelDesc,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: NotificationDeepLink.serializePayload(notification),
      );
      return true;
    } catch (_) {
      // Safe no-op in tests.
      return false;
    }
  }

  /// Cancels any active Android system-tray notifications belonging to chat
  /// messages so opening `/chat` clears stale tray badges immediately.
  Future<void> cancelActiveChatNotifications({
    Iterable<String> notificationIds = const [],
  }) async {
    final idsToCancel = <int>{
      ..._activeChatNotificationIds,
      for (final id in notificationIds) partnerNotificationNumericId(id),
    };
    _activeChatNotificationIds.clear();
    if (!_isAndroid || idsToCancel.isEmpty) return;
    await initialize();
    for (final numericId in idsToCancel) {
      try {
        await _plugin.cancel(id: numericId);
      } catch (_) {
        // Ignore individual cancellation errors.
      }
    }
  }
}
