import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../features/home/domain/dashboard_models.dart';
import '../../features/monthsary/domain/monthsary_models.dart';
import '../../features/pet/domain/pet_models.dart';

/// Supported Peachytwo Dearly Android Home Screen Widgets.
enum DearlyHomeWidgetId {
  mood(
    qualifiedAndroidName: 'com.yuri.dearly.widgets.DearlyMoodWidgetProvider',
    title: 'Us Right Now',
    subtitle: 'Partner mood, live timer, status note & next countdown',
    emoji: '💕',
    launchRoute: '/home',
  ),
  note(
    qualifiedAndroidName: 'com.yuri.dearly.widgets.DearlyNoteWidgetProvider',
    title: 'Sticky Love Note',
    subtitle: 'Latest pastel sticky note from your couple space',
    emoji: '💌',
    launchRoute: '/home',
  ),
  pet(
    qualifiedAndroidName: 'com.yuri.dearly.widgets.DearlyPetWidgetProvider',
    title: 'Couple Pet',
    subtitle: 'Your shared pet’s mood, hunger status & care streak',
    emoji: '🐾',
    launchRoute: '/pet',
  );

  const DearlyHomeWidgetId({
    required this.qualifiedAndroidName,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.launchRoute,
  });

  final String qualifiedAndroidName;
  final String title;
  final String subtitle;
  final String emoji;
  final String launchRoute;
}

/// SharedPreferences keys read by native Kotlin `AppWidgetProvider`s.
abstract final class DearlyHomeWidgetKeys {
  // 1. Us Right Now (Mood & Countdown)
  static const String moodPartnerName = 'dearly_mood_partner_name';
  static const String moodEmoji = 'dearly_mood_emoji';
  static const String moodLabel = 'dearly_mood_label';
  static const String moodCountdownBadge = 'dearly_mood_countdown_badge';
  static const String moodNote = 'dearly_mood_note';
  static const String moodNextEvent = 'dearly_mood_next_event';

  // 2. Sticky Love Note
  static const String noteContent = 'dearly_note_content';
  static const String noteAuthor = 'dearly_note_author';
  static const String noteTint = 'dearly_note_tint';
  static const String noteHearted = 'dearly_note_hearted';

  // 3. Couple Pet
  static const String petName = 'dearly_pet_name';
  static const String petSpeciesStage = 'dearly_pet_species_stage';
  static const String petSummary = 'dearly_pet_summary';
  static const String petStreak = 'dearly_pet_streak';
}

/// Pure, deterministic payload mapping & URI route parsing for Android
/// Home Screen Widgets.
abstract final class DearlyHomeWidgetPayloads {
  static String speciesEmoji(PetSpecies species) => switch (species) {
    PetSpecies.peachCat => '🐱',
    PetSpecies.mochiBunny => '🐰',
    PetSpecies.matchaBear => '🐻',
    PetSpecies.lavenderPuppy => '🐶',
  };

  /// Builds the key-value snapshot for the **Us Right Now** widget.
  static Map<String, Object?> buildMoodPayload({
    required String partnerName,
    PartnerStatus? partnerStatus,
    List<CoupleCountdown> countdowns = const [],
    DateTime? anniversaryDate,
    bool celebrateMonthsary = false,
    DateTime? now,
  }) {
    final cleanPartner = partnerName.trim().isNotEmpty
        ? partnerName.trim()
        : 'Your Partner';
    final effectiveStatus =
        partnerStatus != null && !partnerStatus.isExpired(now: now)
        ? partnerStatus
        : null;

    final emoji = effectiveStatus?.moodEmoji ?? '💕';
    final label = effectiveStatus?.moodLabel ?? 'Thinking of you';
    final timerBadge = effectiveStatus?.countdownLabel(now: now) ?? '';
    final note = effectiveStatus?.hasNote == true
        ? '“${effectiveStatus!.statusNote!}”'
        : effectiveStatus?.hasNowPlaying == true
        ? '${effectiveStatus!.nowPlayingType!.emoji} ${effectiveStatus.nowPlayingType!.actionVerb} ${effectiveStatus.nowPlayingTitle!}'
        : 'Tap to check in together 💕';

    final featured = CountdownMath.selectFeatured(countdowns, now: now);
    final nextEvent = _buildNextEventSummary(
      featuredCountdown: featured,
      anniversaryDate: anniversaryDate,
      celebrateMonthsary: celebrateMonthsary,
      now: now,
    );

    return {
      DearlyHomeWidgetKeys.moodPartnerName: cleanPartner,
      DearlyHomeWidgetKeys.moodEmoji: emoji,
      DearlyHomeWidgetKeys.moodLabel: label,
      DearlyHomeWidgetKeys.moodCountdownBadge: timerBadge,
      DearlyHomeWidgetKeys.moodNote: note,
      DearlyHomeWidgetKeys.moodNextEvent: nextEvent,
    };
  }

  static String _buildNextEventSummary({
    CoupleCountdown? featuredCountdown,
    DateTime? anniversaryDate,
    bool celebrateMonthsary = false,
    DateTime? now,
  }) {
    if (featuredCountdown != null) {
      final badge = featuredCountdown.badgeLabel(now: now);
      return '${featuredCountdown.iconEmoji} ${featuredCountdown.title} · $badge';
    }
    if (anniversaryDate != null) {
      if (celebrateMonthsary) {
        final nextMonth = MonthsaryMath.nextMonthsary(
          anniversaryDate,
          now: now,
        );
        final days = nextMonth.daysUntil;
        final when = days == 0
            ? 'Today!'
            : days == 1
            ? 'Tomorrow'
            : 'In $days days';
        final label = '${MonthsaryMath.ordinal(nextMonth.monthNumber)} Monthsary';
        return '🎉 $label · $when';
      }
      final daysTogether = CountdownMath.daysTogether(
        anniversaryDate,
        now: now,
      );
      if (daysTogether != null) {
        return '💕 Day $daysTogether together';
      }
      final daysUntil = CountdownMath.daysUntilNextAnniversary(
        anniversaryDate,
        now: now,
      );
      return '💕 Anniversary in $daysUntil days';
    }
    return '✨ Add a countdown in Dearly';
  }

  /// Builds the key-value snapshot for the **Sticky Love Note** widget.
  static Map<String, Object?> buildNotePayload({
    LoveNote? latestNote,
    required String? myUserId,
    required String myName,
    required String partnerName,
    DateTime? now,
  }) {
    if (latestNote == null) {
      return {
        DearlyHomeWidgetKeys.noteContent:
            'Leave a sweet sticky love note for each other 💕',
        DearlyHomeWidgetKeys.noteAuthor: 'Peachytwo Dearly',
        DearlyHomeWidgetKeys.noteTint: LoveNoteTint.blush.dbValue,
        DearlyHomeWidgetKeys.noteHearted: false,
      };
    }

    final authorName = latestNote.isAuthoredBy(myUserId)
        ? (myName.trim().isNotEmpty ? myName.trim() : 'You')
        : (partnerName.trim().isNotEmpty ? partnerName.trim() : 'Your Partner');
    final rel = formatRelativeTime(latestNote.createdAt, now: now);

    return {
      DearlyHomeWidgetKeys.noteContent: latestNote.content,
      DearlyHomeWidgetKeys.noteAuthor: 'From $authorName · $rel',
      DearlyHomeWidgetKeys.noteTint: latestNote.paperTint.dbValue,
      DearlyHomeWidgetKeys.noteHearted: latestNote.isHearted,
    };
  }

  /// Builds the key-value snapshot for the **Couple Pet** widget.
  static Map<String, Object?> buildPetPayload({
    CouplePet? pet,
    DateTime? now,
  }) {
    if (pet == null) {
      return {
        DearlyHomeWidgetKeys.petName: 'Adopt your pet',
        DearlyHomeWidgetKeys.petSpeciesStage: '🥚 Cozy Companion',
        DearlyHomeWidgetKeys.petSummary: 'Hatch a shared pet together 💕',
        DearlyHomeWidgetKeys.petStreak: 'Tap to visit Pet Room',
      };
    }

    final stats = CouplePetMath.effectiveStats(pet, now: now);
    final emoji = speciesEmoji(pet.species);
    final speciesStage = '$emoji ${pet.stage.label}';

    String summary;
    if (pet.isAdventureReady(now: now)) {
      summary = 'Back from ${pet.adventureDestination!.label}! 📮';
    } else if (pet.isOnAdventure) {
      final rem = CouplePetMath.formatAdventureRemaining(
        pet.adventureRemaining(now: now),
      );
      summary = 'Exploring ${pet.adventureDestination!.label} · $rem';
    } else if (stats.fullness <= 45) {
      summary = 'Hungry for a treat! 🍑';
    } else if (stats.rest <= 35) {
      summary = 'Sleepy & cozy 💤';
    } else if (stats.happiness <= 45) {
      summary = 'Craving cuddles 💕';
    } else {
      summary = 'Full & happy ✨';
    }

    final streakLabel = pet.careStreak > 0
        ? '🔥 ${pet.careStreak}d care streak · ${pet.treats} treats'
        : '🍑 ${pet.treats} treats ready';

    return {
      DearlyHomeWidgetKeys.petName: pet.name,
      DearlyHomeWidgetKeys.petSpeciesStage: speciesStage,
      DearlyHomeWidgetKeys.petSummary: summary,
      DearlyHomeWidgetKeys.petStreak: streakLabel,
    };
  }

  /// Resolves a widget tap launch URI (`dearly://widget/home` or
  /// `dearly://widget/pet`) into an in-app GoRouter route.
  static String? parseLaunchRoute(Uri? uri) {
    if (uri == null) return null;
    final rawPath = uri.path.isNotEmpty
        ? uri.path
        : (uri.host.isNotEmpty ? '/${uri.host}' : '');
    final normalized = rawPath.toLowerCase();
    if (normalized.contains('pet')) return '/pet';
    if (normalized.contains('home') ||
        normalized.contains('mood') ||
        normalized.contains('note')) {
      return '/home';
    }
    return null;
  }

  /// Returns `true` only on a real Android device runtime (never on web,
  /// desktop, or inside `flutter test`).
  static bool isWidgetRuntimeSupported({
    bool isWeb = kIsWeb,
    TargetPlatform? platform,
    bool? isFlutterTest,
  }) {
    if (isWeb) return false;
    final inTest =
        isFlutterTest ?? Platform.environment.containsKey('FLUTTER_TEST');
    if (inTest) return false;
    final target = platform ?? defaultTargetPlatform;
    return target == TargetPlatform.android;
  }
}

typedef WidgetDataWriter = Future<bool?> Function(String key, Object? value);
typedef WidgetUpdater = Future<bool?> Function(String qualifiedAndroidName);
typedef WidgetPinSupportChecker = Future<bool?> Function();
typedef WidgetPinRequester = Future<void> Function(String qualifiedAndroidName);

/// Safe Flutter-to-Android bridge that writes compact snapshots to
/// SharedPreferences via `home_widget` and refreshes native Kotlin widgets.
///
/// Gracefully no-ops outside Android runtime and in widget tests.
class DearlyHomeWidgetSync {
  DearlyHomeWidgetSync({
    this.supportedOverride,
    WidgetDataWriter? saveData,
    WidgetUpdater? updateWidget,
    WidgetPinSupportChecker? checkPinSupport,
    WidgetPinRequester? requestPin,
  }) : _saveData =
           saveData ?? ((key, value) => HomeWidget.saveWidgetData(key, value)),
       _updateWidget =
           updateWidget ??
           ((name) => HomeWidget.updateWidget(qualifiedAndroidName: name)),
       _checkPinSupport =
           checkPinSupport ?? (() => HomeWidget.isRequestPinWidgetSupported()),
       _requestPin =
           requestPin ??
           ((name) => HomeWidget.requestPinWidget(qualifiedAndroidName: name));

  final bool? supportedOverride;
  final WidgetDataWriter _saveData;
  final WidgetUpdater _updateWidget;
  final WidgetPinSupportChecker _checkPinSupport;
  final WidgetPinRequester _requestPin;

  bool get isSupported =>
      supportedOverride ?? DearlyHomeWidgetPayloads.isWidgetRuntimeSupported();

  Future<bool> _pushPayload(
    DearlyHomeWidgetId widget,
    Map<String, Object?> payload,
  ) async {
    if (!isSupported) return false;
    try {
      for (final entry in payload.entries) {
        await _saveData(entry.key, entry.value);
      }
      await _updateWidget(widget.qualifiedAndroidName);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> syncMoodWidget({
    required String partnerName,
    PartnerStatus? partnerStatus,
    List<CoupleCountdown> countdowns = const [],
    DateTime? anniversaryDate,
    bool celebrateMonthsary = false,
    DateTime? now,
  }) {
    final payload = DearlyHomeWidgetPayloads.buildMoodPayload(
      partnerName: partnerName,
      partnerStatus: partnerStatus,
      countdowns: countdowns,
      anniversaryDate: anniversaryDate,
      celebrateMonthsary: celebrateMonthsary,
      now: now,
    );
    return _pushPayload(DearlyHomeWidgetId.mood, payload);
  }

  Future<bool> syncNoteWidget({
    LoveNote? latestNote,
    required String? myUserId,
    required String myName,
    required String partnerName,
    DateTime? now,
  }) {
    final payload = DearlyHomeWidgetPayloads.buildNotePayload(
      latestNote: latestNote,
      myUserId: myUserId,
      myName: myName,
      partnerName: partnerName,
      now: now,
    );
    return _pushPayload(DearlyHomeWidgetId.note, payload);
  }

  Future<bool> syncPetWidget({
    CouplePet? pet,
    DateTime? now,
  }) {
    final payload = DearlyHomeWidgetPayloads.buildPetPayload(
      pet: pet,
      now: now,
    );
    return _pushPayload(DearlyHomeWidgetId.pet, payload);
  }

  Future<bool> isRequestPinWidgetSupported() async {
    if (!isSupported) return false;
    try {
      return (await _checkPinSupport()) == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPinWidget(DearlyHomeWidgetId widget) async {
    if (!isSupported) return false;
    try {
      final supported = (await _checkPinSupport()) == true;
      if (!supported) return false;
      await _requestPin(widget.qualifiedAndroidName);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Uri?> getInitialLaunchUri() async {
    if (!isSupported) return null;
    try {
      return await HomeWidget.initiallyLaunchedFromHomeWidget();
    } catch (_) {
      return null;
    }
  }

  Stream<Uri?> get widgetClickStream {
    if (!isSupported) return const Stream<Uri?>.empty();
    return HomeWidget.widgetClicked;
  }
}

final dearlyHomeWidgetSyncProvider = Provider<DearlyHomeWidgetSync>(
  (ref) => DearlyHomeWidgetSync(),
);
