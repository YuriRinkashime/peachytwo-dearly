import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device_preferences.dart';

/// Optional preloaded `SharedPreferences` instance injected from `main()`.
///
/// When null (e.g., in standalone widget tests), [DevicePreferencesController]
/// starts with sensible defaults and hydrates lazily if preferences are
/// available.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

abstract final class DevicePreferenceKeys {
  static const graphicsQuality = 'dearly.graphics_quality';
  static const nudgeFrequency = 'dearly.nudge_frequency';
  static const quietStartHour = 'dearly.quiet_start_hour';
  static const quietEndHour = 'dearly.quiet_end_hour';
  static const hapticsEnabled = 'dearly.haptics_enabled';
  static const notificationsEnabled = 'dearly.notifications_enabled';
  static const petRemindersEnabled = 'dearly.pet_reminders_enabled';
  static const hasAskedNotificationPermission =
      'dearly.has_asked_notification_permission';
  static const cachedThemeId = 'dearly.cached_theme_id';
  static const defaultReactionEmoji = 'dearly.default_reaction_emoji';
  static const chatWallpaper = 'dearly.chat_wallpaper';
  static const cardCornerStyle = 'dearly.card_corner_style';
  static const showHomeQuickList = 'dearly.show_home_quick_list';
  static const showHomeLatestDoodle = 'dearly.show_home_latest_doodle';
  static const showHomeCouplePet = 'dearly.show_home_couple_pet';
  static const showHomeMonthsary = 'dearly.show_home_monthsary';
  static const dismissedDecideExplainer = 'dearly.dismissed_decide_explainer';
  static const dismissedTips = 'dearly.dismissed_tips';
  static const boopCooldownUntilMs = 'dearly.boop_cooldown_until_ms';
  static const privacyPinHash = 'dearly.privacy_pin_hash';
}

class DevicePreferencesController extends Notifier<DevicePreferences> {
  SharedPreferences? _prefs;
  bool _hydrating = false;

  @override
  DevicePreferences build() {
    _prefs = ref.watch(sharedPreferencesProvider);
    if (_prefs != null) {
      return _readFromPrefs(_prefs!);
    }
    if (!_hydrating) {
      _hydrating = true;
      unawaited(_hydrateAsync());
    }
    return const DevicePreferences();
  }

  Future<SharedPreferences?> _ensurePrefs() async {
    if (_prefs != null) return _prefs;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (_) {
      return null;
    }
  }

  Future<void> _hydrateAsync() async {
    final prefs = await _ensurePrefs();
    _hydrating = false;
    if (prefs == null) return;
    if (!ref.mounted) return;
    state = _readFromPrefs(prefs);
  }

  DevicePreferences _readFromPrefs(SharedPreferences prefs) {
    return DevicePreferences(
      graphicsQuality: GraphicsQuality.fromStorage(
        prefs.getString(DevicePreferenceKeys.graphicsQuality),
      ),
      nudgeFrequency: NudgeFrequency.fromStorage(
        prefs.getString(DevicePreferenceKeys.nudgeFrequency),
      ),
      quietStartHour: (prefs.getInt(DevicePreferenceKeys.quietStartHour) ?? 22)
          .clamp(0, 23),
      quietEndHour: (prefs.getInt(DevicePreferenceKeys.quietEndHour) ?? 8)
          .clamp(0, 23),
      hapticsEnabled:
          prefs.getBool(DevicePreferenceKeys.hapticsEnabled) ?? true,
      notificationsEnabled:
          prefs.getBool(DevicePreferenceKeys.notificationsEnabled) ?? true,
      petRemindersEnabled:
          prefs.getBool(DevicePreferenceKeys.petRemindersEnabled) ?? true,
      hasAskedNotificationPermission:
          prefs.getBool(DevicePreferenceKeys.hasAskedNotificationPermission) ??
          false,
      cachedThemeId:
          prefs.getString(DevicePreferenceKeys.cachedThemeId) ??
          'strawberry_milk',
      defaultReactionEmoji: normalizeDefaultReactionEmoji(
        prefs.getString(DevicePreferenceKeys.defaultReactionEmoji),
      ),
      chatWallpaper: ChatWallpaperStyle.fromStorage(
        prefs.getString(DevicePreferenceKeys.chatWallpaper),
      ),
      cardCornerStyle: CardCornerStyle.fromStorage(
        prefs.getString(DevicePreferenceKeys.cardCornerStyle),
      ),
      showHomeQuickList:
          prefs.getBool(DevicePreferenceKeys.showHomeQuickList) ?? true,
      showHomeLatestDoodle:
          prefs.getBool(DevicePreferenceKeys.showHomeLatestDoodle) ?? true,
      showHomeCouplePet:
          prefs.getBool(DevicePreferenceKeys.showHomeCouplePet) ?? true,
      showHomeMonthsary:
          prefs.getBool(DevicePreferenceKeys.showHomeMonthsary) ?? true,
      dismissedDecideExplainer:
          prefs.getBool(DevicePreferenceKeys.dismissedDecideExplainer) ?? false,
      dismissedTips: Set<String>.unmodifiable(
        prefs.getStringList(DevicePreferenceKeys.dismissedTips) ??
            const <String>[],
      ),
      boopCooldownUntilMs: prefs.getInt(
        DevicePreferenceKeys.boopCooldownUntilMs,
      ),
      pinHash: prefs.getString(DevicePreferenceKeys.privacyPinHash),
    );
  }

  Future<void> setGraphicsQuality(GraphicsQuality quality) async {
    state = state.copyWith(graphicsQuality: quality);
    final prefs = await _ensurePrefs();
    await prefs?.setString(
      DevicePreferenceKeys.graphicsQuality,
      quality.storageValue,
    );
  }

  Future<void> setNudgeFrequency(NudgeFrequency frequency) async {
    state = state.copyWith(nudgeFrequency: frequency);
    final prefs = await _ensurePrefs();
    await prefs?.setString(
      DevicePreferenceKeys.nudgeFrequency,
      frequency.storageValue,
    );
  }

  Future<void> setQuietHours({
    required int startHour,
    required int endHour,
  }) async {
    final safeStart = startHour.clamp(0, 23);
    final safeEnd = endHour.clamp(0, 23);
    state = state.copyWith(quietStartHour: safeStart, quietEndHour: safeEnd);
    final prefs = await _ensurePrefs();
    await prefs?.setInt(DevicePreferenceKeys.quietStartHour, safeStart);
    await prefs?.setInt(DevicePreferenceKeys.quietEndHour, safeEnd);
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    state = state.copyWith(hapticsEnabled: enabled);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(DevicePreferenceKeys.hapticsEnabled, enabled);
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    state = state.copyWith(notificationsEnabled: enabled);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(DevicePreferenceKeys.notificationsEnabled, enabled);
  }

  Future<void> setPetRemindersEnabled(bool enabled) async {
    state = state.copyWith(petRemindersEnabled: enabled);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(DevicePreferenceKeys.petRemindersEnabled, enabled);
  }

  Future<void> setHasAskedNotificationPermission(bool asked) async {
    state = state.copyWith(hasAskedNotificationPermission: asked);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(
      DevicePreferenceKeys.hasAskedNotificationPermission,
      asked,
    );
  }

  Future<void> setCachedThemeId(String themeId) async {
    if (state.cachedThemeId != themeId) {
      state = state.copyWith(cachedThemeId: themeId);
    }
    final prefs = await _ensurePrefs();
    await prefs?.setString(DevicePreferenceKeys.cachedThemeId, themeId);
  }

  Future<void> setDefaultReactionEmoji(String emoji) async {
    final normalized = normalizeDefaultReactionEmoji(emoji);
    state = state.copyWith(defaultReactionEmoji: normalized);
    final prefs = await _ensurePrefs();
    await prefs?.setString(
      DevicePreferenceKeys.defaultReactionEmoji,
      normalized,
    );
  }

  Future<void> setChatWallpaper(ChatWallpaperStyle style) async {
    state = state.copyWith(chatWallpaper: style);
    final prefs = await _ensurePrefs();
    await prefs?.setString(
      DevicePreferenceKeys.chatWallpaper,
      style.storageValue,
    );
  }

  Future<void> setCardCornerStyle(CardCornerStyle style) async {
    state = state.copyWith(cardCornerStyle: style);
    final prefs = await _ensurePrefs();
    await prefs?.setString(
      DevicePreferenceKeys.cardCornerStyle,
      style.storageValue,
    );
  }

  Future<void> setShowHomeQuickList(bool show) async {
    state = state.copyWith(showHomeQuickList: show);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(DevicePreferenceKeys.showHomeQuickList, show);
  }

  Future<void> setShowHomeLatestDoodle(bool show) async {
    state = state.copyWith(showHomeLatestDoodle: show);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(DevicePreferenceKeys.showHomeLatestDoodle, show);
  }

  Future<void> setShowHomeCouplePet(bool show) async {
    state = state.copyWith(showHomeCouplePet: show);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(DevicePreferenceKeys.showHomeCouplePet, show);
  }

  Future<void> setShowHomeMonthsary(bool show) async {
    state = state.copyWith(showHomeMonthsary: show);
    final prefs = await _ensurePrefs();
    await prefs?.setBool(DevicePreferenceKeys.showHomeMonthsary, show);
  }

  Future<void> setDismissedDecideExplainer(bool dismissed) async {
    final nextTips = Set<String>.from(state.dismissedTips);
    if (dismissed) {
      nextTips.add('decide_explainer');
    } else {
      nextTips.remove('decide_explainer');
    }
    state = state.copyWith(
      dismissedDecideExplainer: dismissed,
      dismissedTips: Set<String>.unmodifiable(nextTips),
    );
    final prefs = await _ensurePrefs();
    await prefs?.setBool(
      DevicePreferenceKeys.dismissedDecideExplainer,
      dismissed,
    );
    await prefs?.setStringList(
      DevicePreferenceKeys.dismissedTips,
      nextTips.toList(),
    );
  }

  Future<void> dismissTip(String tipId) async {
    if (state.isTipDismissed(tipId)) return;
    final nextTips = Set<String>.from(state.dismissedTips)..add(tipId);
    final isDecide = tipId == 'decide_explainer';
    state = state.copyWith(
      dismissedTips: Set<String>.unmodifiable(nextTips),
      dismissedDecideExplainer: isDecide
          ? true
          : state.dismissedDecideExplainer,
    );
    final prefs = await _ensurePrefs();
    await prefs?.setStringList(
      DevicePreferenceKeys.dismissedTips,
      nextTips.toList(),
    );
    if (isDecide) {
      await prefs?.setBool(DevicePreferenceKeys.dismissedDecideExplainer, true);
    }
  }

  Future<void> resetAllTips() async {
    state = state.copyWith(
      dismissedTips: const <String>{},
      dismissedDecideExplainer: false,
    );
    final prefs = await _ensurePrefs();
    await prefs?.remove(DevicePreferenceKeys.dismissedTips);
    await prefs?.setBool(DevicePreferenceKeys.dismissedDecideExplainer, false);
  }

  Future<void> setBoopCooldownUntil(DateTime? until) async {
    if (until == null) {
      state = state.copyWith(clearBoopCooldown: true);
      final prefs = await _ensurePrefs();
      await prefs?.remove(DevicePreferenceKeys.boopCooldownUntilMs);
      return;
    }
    final ms = until.toUtc().millisecondsSinceEpoch;
    state = state.copyWith(boopCooldownUntilMs: ms);
    final prefs = await _ensurePrefs();
    await prefs?.setInt(DevicePreferenceKeys.boopCooldownUntilMs, ms);
  }

  Future<void> setPin(String rawPin) async {
    final hash = PinHasher.hashPin(rawPin);
    state = state.copyWith(pinHash: hash);
    final prefs = await _ensurePrefs();
    await prefs?.setString(DevicePreferenceKeys.privacyPinHash, hash);
  }

  Future<void> clearPin() async {
    state = state.copyWith(clearPinHash: true);
    final prefs = await _ensurePrefs();
    await prefs?.remove(DevicePreferenceKeys.privacyPinHash);
  }

  void hapticSelection() {
    if (state.hapticsEnabled && !state.graphicsQuality.reduceMotion) {
      HapticFeedback.selectionClick();
    }
  }

  void hapticLight() {
    if (state.hapticsEnabled && !state.graphicsQuality.reduceMotion) {
      HapticFeedback.lightImpact();
    }
  }
}

final devicePreferencesProvider =
    NotifierProvider<DevicePreferencesController, DevicePreferences>(
      DevicePreferencesController.new,
    );

final graphicsQualityProvider = Provider<GraphicsQuality>(
  (ref) =>
      ref.watch(devicePreferencesProvider.select((p) => p.graphicsQuality)),
);

final defaultReactionEmojiProvider = Provider<String>(
  (ref) => ref.watch(
    devicePreferencesProvider.select((p) => p.defaultReactionEmoji),
  ),
);

final chatWallpaperProvider = Provider<ChatWallpaperStyle>(
  (ref) => ref.watch(devicePreferencesProvider.select((p) => p.chatWallpaper)),
);

final cardCornerStyleProvider = Provider<CardCornerStyle>(
  (ref) =>
      ref.watch(devicePreferencesProvider.select((p) => p.cardCornerStyle)),
);

@immutable
class PinLockState {
  const PinLockState({
    required this.hasPin,
    required this.isLocked,
    this.failedAttempts = 0,
  });

  final bool hasPin;
  final bool isLocked;
  final int failedAttempts;

  PinLockState copyWith({bool? hasPin, bool? isLocked, int? failedAttempts}) {
    return PinLockState(
      hasPin: hasPin ?? this.hasPin,
      isLocked: isLocked ?? this.isLocked,
      failedAttempts: failedAttempts ?? this.failedAttempts,
    );
  }
}

class PinLockController extends Notifier<PinLockState> {
  bool _hasUnlockedThisSession = false;

  @override
  PinLockState build() {
    final hasPin = ref.watch(devicePreferencesProvider.select((p) => p.hasPin));
    if (!hasPin) {
      _hasUnlockedThisSession = false;
      return const PinLockState(hasPin: false, isLocked: false);
    }
    return PinLockState(hasPin: true, isLocked: !_hasUnlockedThisSession);
  }

  Future<void> enablePin(String pin) async {
    _hasUnlockedThisSession = true;
    await ref.read(devicePreferencesProvider.notifier).setPin(pin);
    state = const PinLockState(hasPin: true, isLocked: false);
  }

  Future<void> removePin() async {
    _hasUnlockedThisSession = false;
    await ref.read(devicePreferencesProvider.notifier).clearPin();
    state = const PinLockState(hasPin: false, isLocked: false);
  }

  void lockIfEnabled() {
    final hasPin = ref.read(devicePreferencesProvider).hasPin;
    if (!hasPin) return;
    _hasUnlockedThisSession = false;
    state = PinLockState(
      hasPin: true,
      isLocked: true,
      failedAttempts: state.failedAttempts,
    );
  }

  bool unlock(String pin) {
    final storedHash = ref.read(devicePreferencesProvider).pinHash;
    final ok = PinHasher.verifyPin(pin, storedHash);
    if (ok) {
      _hasUnlockedThisSession = true;
      state = const PinLockState(hasPin: true, isLocked: false);
      return true;
    }
    state = state.copyWith(failedAttempts: state.failedAttempts + 1);
    return false;
  }
}

final pinLockControllerProvider =
    NotifierProvider<PinLockController, PinLockState>(PinLockController.new);
