import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Per-device graphics quality preset.
///
/// Stored strictly locally via `shared_preferences` and never synced to the
/// partner's device so older and newer phones each run comfortably.
enum GraphicsQuality {
  lite(
    storageValue: 'lite',
    label: 'Lite',
    wizardTitle: 'Lite (Smooth & Battery Friendly)',
    subtitle: 'Flat pastels, instant transitions and no blur.',
  ),
  balanced(
    storageValue: 'balanced',
    label: 'Balanced',
    wizardTitle: 'Balanced (Recommended)',
    subtitle: 'Soft shadows, smooth fades and light taps.',
  ),
  high(
    storageValue: 'high',
    label: 'High / Ultra',
    wizardTitle: 'High / Ultra',
    subtitle: 'Frosted cards, sparkles, spring motion and edge swipes.',
  );

  const GraphicsQuality({
    required this.storageValue,
    required this.label,
    required this.wizardTitle,
    required this.subtitle,
  });

  final String storageValue;
  final String label;
  final String wizardTitle;
  final String subtitle;

  bool get enableShadows => this != GraphicsQuality.lite;
  bool get enableSparklesAndGlow => this == GraphicsQuality.high;
  bool get reduceMotion => this == GraphicsQuality.lite;

  static GraphicsQuality fromStorage(String? value) {
    for (final q in GraphicsQuality.values) {
      if (q.storageValue == value) return q;
    }
    return GraphicsQuality.balanced;
  }
}

/// Frequency for locally scheduled random sweet couple nudges.
enum NudgeFrequency {
  off(
    storageValue: 'off',
    label: 'Off',
    subtitle: 'No random nudge reminders',
    nudgesPerDay: 0,
  ),
  cozy(
    storageValue: 'cozy',
    label: 'Cozy',
    subtitle: '1 gentle nudge per day',
    nudgesPerDay: 1,
  ),
  lively(
    storageValue: 'lively',
    label: 'Lively',
    subtitle: '2–3 warm nudges per day',
    nudgesPerDay: 3,
  );

  const NudgeFrequency({
    required this.storageValue,
    required this.label,
    required this.subtitle,
    required this.nudgesPerDay,
  });

  final String storageValue;
  final String label;
  final String subtitle;
  final int nudgesPerDay;

  static NudgeFrequency fromStorage(String? value) {
    for (final f in NudgeFrequency.values) {
      if (f.storageValue == value) return f;
    }
    return NudgeFrequency.cozy;
  }
}

/// SHA-256 helper for the optional 4-digit local Privacy PIN.
abstract final class PinHasher {
  static const _domainPrefix = 'peachytwo.dearly.pin.v1:';
  static final RegExp _fourDigits = RegExp(r'^\d{4}$');

  static bool isValidPin(String pin) => _fourDigits.hasMatch(pin);

  static String hashPin(String pin) {
    if (!isValidPin(pin)) {
      throw ArgumentError.value(pin, 'pin', 'PIN must be exactly 4 digits.');
    }
    final bytes = utf8.encode('$_domainPrefix$pin');
    return sha256.convert(bytes).toString();
  }

  static bool verifyPin(String pin, String? storedHash) {
    if (storedHash == null || storedHash.isEmpty || !isValidPin(pin)) {
      return false;
    }
    final candidate = hashPin(pin);
    if (candidate.length != storedHash.length) return false;
    // Constant-time comparison.
    var diff = 0;
    for (var i = 0; i < candidate.length; i++) {
      diff |= candidate.codeUnitAt(i) ^ storedHash.codeUnitAt(i);
    }
    return diff == 0;
  }
}

/// Curated emoji choices for the per-device double-tap default reaction.
const List<String> kDefaultReactionChoices = [
  '❤️',
  '🥰',
  '🥺',
  '😂',
  '🍑',
  '✨',
  '🔥',
];

const String kFallbackDefaultReactionEmoji = '❤️';

String normalizeDefaultReactionEmoji(String? raw) {
  final trimmed = raw?.trim();
  if (trimmed != null && kDefaultReactionChoices.contains(trimmed)) {
    return trimmed;
  }
  return kFallbackDefaultReactionEmoji;
}

/// Local per-device chat background pattern painted behind chat bubbles.
enum ChatWallpaperStyle {
  clean(
    storageValue: 'clean',
    label: 'Clean',
    subtitle: 'Pure soft pastel canvas',
  ),
  softHearts(
    storageValue: 'soft_hearts',
    label: 'Soft Hearts',
    subtitle: 'Subtle floating pastel hearts',
  ),
  tinyStars(
    storageValue: 'tiny_stars',
    label: 'Tiny Stars',
    subtitle: 'Gentle twinkling starlight',
  ),
  cozyGrid(
    storageValue: 'cozy_grid',
    label: 'Cozy Grid',
    subtitle: 'Stationery notebook grid',
  ),
  warmDots(
    storageValue: 'warm_dots',
    label: 'Warm Dots',
    subtitle: 'Soft polka-dot paper',
  );

  const ChatWallpaperStyle({
    required this.storageValue,
    required this.label,
    required this.subtitle,
  });

  final String storageValue;
  final String label;
  final String subtitle;

  static ChatWallpaperStyle fromStorage(String? value) {
    for (final style in ChatWallpaperStyle.values) {
      if (style.storageValue == value) return style;
    }
    return ChatWallpaperStyle.clean;
  }
}

/// Local per-device card corner style read by `PastelCard`.
enum CardCornerStyle {
  cozy(
    storageValue: 'cozy',
    label: 'Cozy',
    subtitle: '24px soft rounded corners',
    radius: 24.0,
  ),
  crisp(
    storageValue: 'crisp',
    label: 'Crisp',
    subtitle: '14px clean modern corners',
    radius: 14.0,
  );

  const CardCornerStyle({
    required this.storageValue,
    required this.label,
    required this.subtitle,
    required this.radius,
  });

  final String storageValue;
  final String label;
  final String subtitle;
  final double radius;

  static CardCornerStyle fromStorage(String? value) {
    for (final style in CardCornerStyle.values) {
      if (style.storageValue == value) return style;
    }
    return CardCornerStyle.cozy;
  }
}

@immutable
class DevicePreferences {
  const DevicePreferences({
    this.graphicsQuality = GraphicsQuality.balanced,
    this.nudgeFrequency = NudgeFrequency.cozy,
    this.quietStartHour = 22,
    this.quietEndHour = 8,
    this.hapticsEnabled = true,
    this.notificationsEnabled = true,
    this.petRemindersEnabled = true,
    this.hasAskedNotificationPermission = false,
    this.cachedThemeId = 'strawberry_milk',
    this.defaultReactionEmoji = kFallbackDefaultReactionEmoji,
    this.chatWallpaper = ChatWallpaperStyle.clean,
    this.cardCornerStyle = CardCornerStyle.cozy,
    this.showHomeQuickList = true,
    this.showHomeLatestDoodle = true,
    this.showHomeCouplePet = true,
    this.showHomeMonthsary = true,
    this.dismissedDecideExplainer = false,
    this.dismissedTips = const <String>{},
    this.boopCooldownUntilMs,
    this.pinHash,
  });

  final GraphicsQuality graphicsQuality;
  final NudgeFrequency nudgeFrequency;
  final int quietStartHour;
  final int quietEndHour;
  final bool hapticsEnabled;
  final bool notificationsEnabled;
  final bool petRemindersEnabled;
  final bool hasAskedNotificationPermission;
  final String cachedThemeId;
  final String defaultReactionEmoji;
  final ChatWallpaperStyle chatWallpaper;
  final CardCornerStyle cardCornerStyle;
  final bool showHomeQuickList;
  final bool showHomeLatestDoodle;
  final bool showHomeCouplePet;
  final bool showHomeMonthsary;
  final bool dismissedDecideExplainer;
  final Set<String> dismissedTips;
  final int? boopCooldownUntilMs;
  final String? pinHash;

  int get visibleOptionalHomeSectionCount =>
      (showHomeQuickList ? 1 : 0) +
      (showHomeLatestDoodle ? 1 : 0) +
      (showHomeCouplePet ? 1 : 0) +
      (showHomeMonthsary ? 1 : 0);

  bool isTipDismissed(String tipId) {
    if (tipId == 'decide_explainer' && dismissedDecideExplainer) return true;
    return dismissedTips.contains(tipId);
  }

  bool get hasPin => pinHash != null && pinHash!.isNotEmpty;

  DateTime? get boopCooldownUntil => boopCooldownUntilMs == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(boopCooldownUntilMs!, isUtc: true);

  DevicePreferences copyWith({
    GraphicsQuality? graphicsQuality,
    NudgeFrequency? nudgeFrequency,
    int? quietStartHour,
    int? quietEndHour,
    bool? hapticsEnabled,
    bool? notificationsEnabled,
    bool? petRemindersEnabled,
    bool? hasAskedNotificationPermission,
    String? cachedThemeId,
    String? defaultReactionEmoji,
    ChatWallpaperStyle? chatWallpaper,
    CardCornerStyle? cardCornerStyle,
    bool? showHomeQuickList,
    bool? showHomeLatestDoodle,
    bool? showHomeCouplePet,
    bool? showHomeMonthsary,
    bool? dismissedDecideExplainer,
    Set<String>? dismissedTips,
    int? boopCooldownUntilMs,
    bool clearBoopCooldown = false,
    String? pinHash,
    bool clearPinHash = false,
  }) {
    return DevicePreferences(
      graphicsQuality: graphicsQuality ?? this.graphicsQuality,
      nudgeFrequency: nudgeFrequency ?? this.nudgeFrequency,
      quietStartHour: (quietStartHour ?? this.quietStartHour).clamp(0, 23),
      quietEndHour: (quietEndHour ?? this.quietEndHour).clamp(0, 23),
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      petRemindersEnabled: petRemindersEnabled ?? this.petRemindersEnabled,
      hasAskedNotificationPermission:
          hasAskedNotificationPermission ?? this.hasAskedNotificationPermission,
      cachedThemeId: cachedThemeId ?? this.cachedThemeId,
      defaultReactionEmoji: defaultReactionEmoji == null
          ? this.defaultReactionEmoji
          : normalizeDefaultReactionEmoji(defaultReactionEmoji),
      chatWallpaper: chatWallpaper ?? this.chatWallpaper,
      cardCornerStyle: cardCornerStyle ?? this.cardCornerStyle,
      showHomeQuickList: showHomeQuickList ?? this.showHomeQuickList,
      showHomeLatestDoodle: showHomeLatestDoodle ?? this.showHomeLatestDoodle,
      showHomeCouplePet: showHomeCouplePet ?? this.showHomeCouplePet,
      showHomeMonthsary: showHomeMonthsary ?? this.showHomeMonthsary,
      dismissedDecideExplainer:
          dismissedDecideExplainer ?? this.dismissedDecideExplainer,
      dismissedTips: dismissedTips ?? this.dismissedTips,
      boopCooldownUntilMs: clearBoopCooldown
          ? null
          : (boopCooldownUntilMs ?? this.boopCooldownUntilMs),
      pinHash: clearPinHash ? null : (pinHash ?? this.pinHash),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DevicePreferences &&
            other.graphicsQuality == graphicsQuality &&
            other.nudgeFrequency == nudgeFrequency &&
            other.quietStartHour == quietStartHour &&
            other.quietEndHour == quietEndHour &&
            other.hapticsEnabled == hapticsEnabled &&
            other.notificationsEnabled == notificationsEnabled &&
            other.petRemindersEnabled == petRemindersEnabled &&
            other.hasAskedNotificationPermission ==
                hasAskedNotificationPermission &&
            other.cachedThemeId == cachedThemeId &&
            other.defaultReactionEmoji == defaultReactionEmoji &&
            other.chatWallpaper == chatWallpaper &&
            other.cardCornerStyle == cardCornerStyle &&
            other.showHomeQuickList == showHomeQuickList &&
            other.showHomeLatestDoodle == showHomeLatestDoodle &&
            other.showHomeCouplePet == showHomeCouplePet &&
            other.showHomeMonthsary == showHomeMonthsary &&
            other.dismissedDecideExplainer == dismissedDecideExplainer &&
            setEquals(other.dismissedTips, dismissedTips) &&
            other.boopCooldownUntilMs == boopCooldownUntilMs &&
            other.pinHash == pinHash);
  }

  @override
  int get hashCode => Object.hashAll([
    graphicsQuality,
    nudgeFrequency,
    quietStartHour,
    quietEndHour,
    hapticsEnabled,
    notificationsEnabled,
    petRemindersEnabled,
    hasAskedNotificationPermission,
    cachedThemeId,
    defaultReactionEmoji,
    chatWallpaper,
    cardCornerStyle,
    showHomeQuickList,
    showHomeLatestDoodle,
    showHomeCouplePet,
    showHomeMonthsary,
    dismissedDecideExplainer,
    Object.hashAllUnordered(dismissedTips),
    boopCooldownUntilMs,
    pinHash,
  ]);
}
