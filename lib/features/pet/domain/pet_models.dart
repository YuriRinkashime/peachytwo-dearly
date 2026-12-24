import 'package:material_ui/material_ui.dart';

import '../../home/domain/dashboard_models.dart';

enum PetSpecies {
  peachCat(
    dbValue: 'peach_cat',
    label: 'Peach Cat',
    tagline: 'Purrs in sunny windowsills',
    bodyColor: Color(0xFFFFD8C8),
    earInnerColor: Color(0xFFF6A5B8),
  ),
  mochiBunny(
    dbValue: 'mochi_bunny',
    label: 'Mochi Bunny',
    tagline: 'Soft hops and sweet noses',
    bodyColor: Color(0xFFFFEEF3),
    earInnerColor: Color(0xFFF6B0C4),
  ),
  matchaBear(
    dbValue: 'matcha_bear',
    label: 'Matcha Bear',
    tagline: 'Warm hugs and tea naps',
    bodyColor: Color(0xFFD9E9D0),
    earInnerColor: Color(0xFFA8CCA1),
  ),
  lavenderPuppy(
    dbValue: 'lavender_puppy',
    label: 'Lavender Puppy',
    tagline: 'Tail wags and loyal cuddles',
    bodyColor: Color(0xFFE7DCFA),
    earInnerColor: Color(0xFFC3A9F5),
  );

  const PetSpecies({
    required this.dbValue,
    required this.label,
    required this.tagline,
    required this.bodyColor,
    required this.earInnerColor,
  });

  final String dbValue;
  final String label;
  final String tagline;
  final Color bodyColor;
  final Color earInnerColor;

  static PetSpecies fromDbValue(String? value) {
    for (final s in PetSpecies.values) {
      if (s.dbValue == value) return s;
    }
    return PetSpecies.peachCat;
  }
}

enum PetStage {
  egg(dbValue: 'egg', label: 'Cozy Egg', minXp: 0, nextStageXp: 30),
  baby(dbValue: 'baby', label: 'Baby Pal', minXp: 30, nextStageXp: 120),
  companion(
    dbValue: 'companion',
    label: 'Companion',
    minXp: 120,
    nextStageXp: null,
  );

  const PetStage({
    required this.dbValue,
    required this.label,
    required this.minXp,
    required this.nextStageXp,
  });

  final String dbValue;
  final String label;
  final int minXp;
  final int? nextStageXp;

  static PetStage fromDbValue(String? value) {
    for (final s in PetStage.values) {
      if (s.dbValue == value) return s;
    }
    return PetStage.egg;
  }
}

enum PetCareAction {
  feed(
    dbValue: 'feed',
    label: 'Feed',
    pastVerb: 'fed',
    emoji: '🍑',
    cooldown: Duration(hours: 2),
    costTreats: 1,
    xpGain: 12,
  ),
  cuddle(
    dbValue: 'cuddle',
    label: 'Cuddle',
    pastVerb: 'cuddled',
    emoji: '🤗',
    cooldown: Duration(minutes: 30),
    costTreats: 0,
    xpGain: 8,
  ),
  play(
    dbValue: 'play',
    label: 'Play',
    pastVerb: 'played with',
    emoji: '🧶',
    cooldown: Duration(hours: 1),
    costTreats: 0,
    xpGain: 10,
  ),
  tuckIn(
    dbValue: 'tuck_in',
    label: 'Tuck In',
    pastVerb: 'tucked in',
    emoji: '🌙',
    cooldown: Duration(hours: 4),
    costTreats: 0,
    xpGain: 10,
  );

  const PetCareAction({
    required this.dbValue,
    required this.label,
    required this.pastVerb,
    required this.emoji,
    required this.cooldown,
    required this.costTreats,
    required this.xpGain,
  });

  final String dbValue;
  final String label;
  final String pastVerb;
  final String emoji;
  final Duration cooldown;
  final int costTreats;
  final int xpGain;

  static PetCareAction? tryFromDbValue(String? value) {
    for (final a in PetCareAction.values) {
      if (a.dbValue == value) return a;
    }
    return null;
  }
}

enum PetAccessory {
  ribbon(
    dbValue: 'ribbon',
    label: 'Blush Ribbon',
    emoji: '🎀',
    requiredXp: 0,
  ),
  sprout(
    dbValue: 'sprout',
    label: 'Tiny Sprout',
    emoji: '🌱',
    requiredXp: 30,
  ),
  beret(
    dbValue: 'beret',
    label: 'Cozy Beret',
    emoji: '🎨',
    requiredXp: 75,
  ),
  scarf(
    dbValue: 'scarf',
    label: 'Knit Scarf',
    emoji: '🧣',
    requiredXp: 120,
  );

  const PetAccessory({
    required this.dbValue,
    required this.label,
    required this.emoji,
    required this.requiredXp,
  });

  final String dbValue;
  final String label;
  final String emoji;
  final int requiredXp;

  bool isUnlockedFor(int xp) => xp >= requiredXp;

  static PetAccessory? tryFromDbValue(String? value) {
    if (value == null) return null;
    for (final a in PetAccessory.values) {
      if (a.dbValue == value) return a;
    }
    return null;
  }
}

@immutable
class CouplePet {
  const CouplePet({
    required this.coupleId,
    required this.species,
    required this.name,
    required this.xp,
    required this.stage,
    required this.treats,
    required this.hunger,
    required this.happiness,
    required this.energy,
    this.accessory,
    this.lastFedAt,
    this.lastCuddledAt,
    this.lastPlayedAt,
    this.lastTuckedAt,
    this.lastCaredBy,
    this.lastAction,
    required this.updatedAt,
  });

  static const int maxNameLength = 24;
  static const int sleepyFloor = 20;

  final String coupleId;
  final PetSpecies species;
  final String name;
  final int xp;
  final PetStage stage;
  final int treats;
  final int hunger;
  final int happiness;
  final int energy;
  final PetAccessory? accessory;
  final DateTime? lastFedAt;
  final DateTime? lastCuddledAt;
  final DateTime? lastPlayedAt;
  final DateTime? lastTuckedAt;
  final String? lastCaredBy;
  final String? lastAction;
  final DateTime updatedAt;

  DateTime? lastActionTime(PetCareAction action) => switch (action) {
    PetCareAction.feed => lastFedAt,
    PetCareAction.cuddle => lastCuddledAt,
    PetCareAction.play => lastPlayedAt,
    PetCareAction.tuckIn => lastTuckedAt,
  };

  factory CouplePet.fromJson(Map<String, dynamic> json) {
    DateTime? parseTs(Object? v) =>
        v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toUtc() : null;

    final xp = (json['xp'] as num?)?.toInt() ?? 0;
    return CouplePet(
      coupleId: json['couple_id'] as String,
      species: PetSpecies.fromDbValue(json['species'] as String?),
      name: (json['name'] as String?) ?? 'Mochi',
      xp: xp,
      stage: PetStage.fromDbValue(json['stage'] as String?),
      treats: (json['treats'] as num?)?.toInt() ?? 0,
      hunger: (json['hunger'] as num?)?.toInt() ?? 80,
      happiness: (json['happiness'] as num?)?.toInt() ?? 80,
      energy: (json['energy'] as num?)?.toInt() ?? 80,
      accessory: PetAccessory.tryFromDbValue(json['accessory'] as String?),
      lastFedAt: parseTs(json['last_fed_at']),
      lastCuddledAt: parseTs(json['last_cuddled_at']),
      lastPlayedAt: parseTs(json['last_played_at']),
      lastTuckedAt: parseTs(json['last_tucked_at']),
      lastCaredBy: json['last_cared_by'] as String?,
      lastAction: json['last_action'] as String?,
      updatedAt: parseTs(json['updated_at']) ?? DateTime.now().toUtc(),
    );
  }
}

@immutable
class PetEffectiveStats {
  const PetEffectiveStats({
    required this.fullness,
    required this.happiness,
    required this.rest,
  });

  final int fullness;
  final int happiness;
  final int rest;

  bool get isSleepy => rest <= 35 || fullness <= 30 || happiness <= 30;
  bool get isRadiant => fullness >= 75 && happiness >= 75 && rest >= 65;
}

@immutable
class CouplePetCareResult {
  const CouplePetCareResult({
    required this.ok,
    this.reason,
    required this.retryAfterSeconds,
    this.xpGained = 0,
    this.evolved = false,
    this.pet,
  });

  final bool ok;
  final String? reason;
  final int retryAfterSeconds;
  final int xpGained;
  final bool evolved;
  final CouplePet? pet;

  factory CouplePetCareResult.fromJson(Map<String, dynamic> json) {
    final petJson = json['pet'];
    return CouplePetCareResult(
      ok: json['ok'] == true,
      reason: json['reason'] as String?,
      retryAfterSeconds: (json['retry_after_seconds'] as num?)?.toInt() ?? 0,
      xpGained: (json['xp_gained'] as num?)?.toInt() ?? 0,
      evolved: json['evolved'] == true,
      pet: petJson is Map<String, dynamic> ? CouplePet.fromJson(petJson) : null,
    );
  }
}

/// Pure evolution, gentle decay (sleepy floor 20, never permadeath),
/// and cooldown math for Shared Couple Pet.
abstract final class CouplePetMath {
  static PetStage stageForXp(int xp) {
    if (xp >= 120) return PetStage.companion;
    if (xp >= 30) return PetStage.baby;
    return PetStage.egg;
  }

  /// Fraction (0.0..1.0) toward the next evolution stage.
  static double stageProgress(int xp) {
    final stage = stageForXp(xp);
    final next = stage.nextStageXp;
    if (next == null) return 1.0;
    final span = next - stage.minXp;
    if (span <= 0) return 1.0;
    return ((xp - stage.minXp) / span).clamp(0.0, 1.0);
  }

  /// Gently decays stored stats over elapsed hours down to [CouplePet.sleepyFloor] (20).
  /// Pets never die — they simply get sleepy until cared for again.
  static PetEffectiveStats effectiveStats(CouplePet pet, {DateTime? now}) {
    final current = (now ?? DateTime.now()).toUtc();
    final elapsedSeconds = current.difference(pet.updatedAt.toUtc()).inSeconds;
    final hours = elapsedSeconds > 0 ? elapsedSeconds / 3600.0 : 0.0;

    int decayStat(int base, double ratePerHour) {
      final lost = (hours * ratePerHour).floor();
      return (base - lost).clamp(CouplePet.sleepyFloor, 100);
    }

    return PetEffectiveStats(
      fullness: decayStat(pet.hunger, 2.0),
      happiness: decayStat(pet.happiness, 1.5),
      rest: decayStat(pet.energy, 1.5),
    );
  }

  static int remainingCooldownSeconds(
    CouplePet pet,
    PetCareAction action, {
    DateTime? now,
  }) {
    final last = pet.lastActionTime(action);
    if (last == null) return 0;
    final current = (now ?? DateTime.now()).toUtc();
    final unlockAt = last.toUtc().add(action.cooldown);
    final diffMs = unlockAt.difference(current).inMilliseconds;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  static String formatCooldown(int seconds) {
    if (seconds <= 0) return 'Ready';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    if (hours > 0) {
      return minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
    }
    if (minutes > 0) {
      return '${minutes}m';
    }
    return '${secs}s';
  }

  static String moodLabel(PetEffectiveStats stats) {
    if (stats.rest <= 35) return 'Sleepy & cozy 💤';
    if (stats.fullness <= 35) return 'Ready for a treat 🍑';
    if (stats.happiness <= 40) return 'Craving cuddles 💕';
    if (stats.isRadiant) return 'Over the moon ✨';
    return 'Happy & cozy 🌸';
  }

  static String formatLastCareNote(
    CouplePet pet, {
    required String? myUserId,
    required String myName,
    required String partnerName,
    DateTime? now,
  }) {
    final actor = pet.lastCaredBy == null
        ? null
        : pet.lastCaredBy == myUserId
        ? myName
        : partnerName;
    final timeStr = formatRelativeTime(pet.updatedAt, now: now);
    final action = PetCareAction.tryFromDbValue(pet.lastAction);
    if (actor != null && action != null) {
      return '$actor ${action.pastVerb} ${pet.name} $timeStr';
    }
    if (actor != null && pet.lastAction == 'adopted') {
      return '$actor adopted ${pet.name} $timeStr';
    }
    return '${pet.name} is keeping your space warm';
  }
}
