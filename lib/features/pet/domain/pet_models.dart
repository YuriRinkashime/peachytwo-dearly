import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/sweet_nudge_scheduler.dart';
import '../../../core/preferences/device_preferences.dart';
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
  ),
  flowerCrown(
    dbValue: 'flower_crown',
    label: 'Flower Crown',
    emoji: '🌼',
    requiredXp: 0,
    priceTreats: 5,
  ),
  cozyHoodie(
    dbValue: 'cozy_hoodie',
    label: 'Cozy Hoodie',
    emoji: '🧥',
    requiredXp: 0,
    priceTreats: 6,
  ),
  tinyGlasses(
    dbValue: 'tiny_glasses',
    label: 'Tiny Glasses',
    emoji: '🤓',
    requiredXp: 0,
    priceTreats: 5,
  ),
  strawberryHat(
    dbValue: 'strawberry_hat',
    label: 'Strawberry Hat',
    emoji: '🍓',
    requiredXp: 0,
    priceTreats: 7,
  );

  const PetAccessory({
    required this.dbValue,
    required this.label,
    required this.emoji,
    required this.requiredXp,
    this.priceTreats = 0,
  });

  final String dbValue;
  final String label;
  final String emoji;
  final int requiredXp;
  final int priceTreats;

  bool get isShopOutfit => priceTreats > 0;

  bool isUnlockedFor(int xp, {List<String> ownedAccessories = const []}) {
    if (isShopOutfit) return ownedAccessories.contains(dbValue);
    return xp >= requiredXp || ownedAccessories.contains(dbValue);
  }

  static PetAccessory? tryFromDbValue(String? value) {
    if (value == null) return null;
    for (final a in PetAccessory.values) {
      if (a.dbValue == value) return a;
    }
    return null;
  }
}

// -----------------------------------------------------------------------------
// Pet 2.0: Cozy Room Shop, 2-Hour Adventures, Stickers & Care Diary
// -----------------------------------------------------------------------------

enum PetRoomBackdrop {
  sunnyWindow(
    dbValue: 'sunny_window',
    label: 'Sunny Window',
    emoji: '☀️',
    priceTreats: 0,
    topColor: Color(0xFFFFF4E6),
    bottomColor: Color(0xFFFFE5EE),
    accentColor: Color(0xFFFFD0B5),
  ),
  sakuraCafe(
    dbValue: 'sakura_cafe',
    label: 'Sakura Cafe',
    emoji: '🌸',
    priceTreats: 4,
    topColor: Color(0xFFFFECF2),
    bottomColor: Color(0xFFFED7E4),
    accentColor: Color(0xFFF59BB4),
  ),
  peachMeadow(
    dbValue: 'peach_meadow',
    label: 'Peach Meadow',
    emoji: '🌿',
    priceTreats: 5,
    topColor: Color(0xFFFFF5E4),
    bottomColor: Color(0xFFE3F2DC),
    accentColor: Color(0xFF9AC99E),
  ),
  cozyLibrary(
    dbValue: 'cozy_library',
    label: 'Cozy Library',
    emoji: '📚',
    priceTreats: 6,
    topColor: Color(0xFFF7EAD9),
    bottomColor: Color(0xFFEBD6C3),
    accentColor: Color(0xFFC99D7A),
  ),
  starryLoft(
    dbValue: 'starry_loft',
    label: 'Starry Loft',
    emoji: '🌌',
    priceTreats: 8,
    topColor: Color(0xFF2D2745),
    bottomColor: Color(0xFF473A66),
    accentColor: Color(0xFFC9B4FA),
  );

  const PetRoomBackdrop({
    required this.dbValue,
    required this.label,
    required this.emoji,
    required this.priceTreats,
    required this.topColor,
    required this.bottomColor,
    required this.accentColor,
  });

  final String dbValue;
  final String label;
  final String emoji;
  final int priceTreats;
  final Color topColor;
  final Color bottomColor;
  final Color accentColor;

  bool get isDark => this == PetRoomBackdrop.starryLoft;

  static PetRoomBackdrop fromDbValue(String? value) {
    for (final b in PetRoomBackdrop.values) {
      if (b.dbValue == value) return b;
    }
    return PetRoomBackdrop.sunnyWindow;
  }
}

enum PetRoomProp {
  fairyLights(
    dbValue: 'fairy_lights',
    label: 'Fairy Lights',
    emoji: '✨',
    priceTreats: 4,
    alignment: Alignment(0.0, -0.88),
  ),
  pottedMonstera(
    dbValue: 'potted_monstera',
    label: 'Potted Plant',
    emoji: '🪴',
    priceTreats: 4,
    alignment: Alignment(-0.84, 0.72),
  ),
  plushCushion(
    dbValue: 'plush_cushion',
    label: 'Plush Cushion',
    emoji: '🛋️',
    priceTreats: 5,
    alignment: Alignment(0.82, 0.74),
  ),
  teaSet(
    dbValue: 'tea_set',
    label: 'Matcha Tea Set',
    emoji: '🍵',
    priceTreats: 6,
    alignment: Alignment(-0.78, -0.42),
  ),
  vinylPlayer(
    dbValue: 'vinyl_player',
    label: 'Vinyl Player',
    emoji: '🎵',
    priceTreats: 7,
    alignment: Alignment(0.80, -0.40),
  ),
  moonLamp(
    dbValue: 'moon_lamp',
    label: 'Moon Lamp',
    emoji: '🌙',
    priceTreats: 8,
    alignment: Alignment(0.74, -0.78),
  );

  const PetRoomProp({
    required this.dbValue,
    required this.label,
    required this.emoji,
    required this.priceTreats,
    required this.alignment,
  });

  final String dbValue;
  final String label;
  final String emoji;
  final int priceTreats;
  final Alignment alignment;

  static PetRoomProp? tryFromDbValue(String? value) {
    for (final p in PetRoomProp.values) {
      if (p.dbValue == value) return p;
    }
    return null;
  }
}

enum PetAdventureDestination {
  bobaAlley(
    dbValue: 'boba_alley',
    label: 'Boba Alley',
    emoji: '🧋',
    tagline: 'Sweet pearls & cozy lantern stalls',
  ),
  starlightHill(
    dbValue: 'starlight_hill',
    label: 'Starlight Hill',
    emoji: '🌠',
    tagline: 'Fireflies & wishes in the breeze',
  ),
  strawberryOrchard(
    dbValue: 'strawberry_orchard',
    label: 'Strawberry Orchard',
    emoji: '🍓',
    tagline: 'Sun-warmed berries & picnic baskets',
  ),
  cozyBookshop(
    dbValue: 'cozy_bookshop',
    label: 'Cozy Bookshop',
    emoji: '📚',
    tagline: 'Hidden letters & warm tea nooks',
  ),
  moonlitBeach(
    dbValue: 'moonlit_beach',
    label: 'Moonlit Beach',
    emoji: '🐚',
    tagline: 'Soft waves & pastel seashells',
  );

  const PetAdventureDestination({
    required this.dbValue,
    required this.label,
    required this.emoji,
    required this.tagline,
  });

  static const Duration adventureDuration = Duration(hours: 2);

  final String dbValue;
  final String label;
  final String emoji;
  final String tagline;

  static PetAdventureDestination? tryFromDbValue(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final d in PetAdventureDestination.values) {
      if (d.dbValue == value) return d;
    }
    return null;
  }
}

@immutable
class PetCollectibleSticker {
  const PetCollectibleSticker({
    required this.id,
    required this.emoji,
    required this.title,
    required this.placeLabel,
  });

  final String id;
  final String emoji;
  final String title;
  final String placeLabel;

  static const List<PetCollectibleSticker> catalog = [
    PetCollectibleSticker(
      id: 'sticker_boba_cup',
      emoji: '🧋',
      title: 'Brown Sugar Boba',
      placeLabel: 'Boba Alley',
    ),
    PetCollectibleSticker(
      id: 'sticker_tapioca_cat',
      emoji: '🐱',
      title: 'Tapioca Mascot',
      placeLabel: 'Boba Alley',
    ),
    PetCollectibleSticker(
      id: 'sticker_star_jar',
      emoji: '🫙',
      title: 'Starlight Jar',
      placeLabel: 'Starlight Hill',
    ),
    PetCollectibleSticker(
      id: 'sticker_shooting_star',
      emoji: '🌠',
      title: 'Wishing Comet',
      placeLabel: 'Starlight Hill',
    ),
    PetCollectibleSticker(
      id: 'sticker_berry_basket',
      emoji: '🍓',
      title: 'Berry Basket',
      placeLabel: 'Strawberry Orchard',
    ),
    PetCollectibleSticker(
      id: 'sticker_jam_toast',
      emoji: '🍞',
      title: 'Strawberry Jam Toast',
      placeLabel: 'Strawberry Orchard',
    ),
    PetCollectibleSticker(
      id: 'sticker_tiny_novel',
      emoji: '📖',
      title: 'Pocket Love Story',
      placeLabel: 'Cozy Bookshop',
    ),
    PetCollectibleSticker(
      id: 'sticker_wax_seal',
      emoji: '💌',
      title: 'Pink Wax Seal',
      placeLabel: 'Cozy Bookshop',
    ),
    PetCollectibleSticker(
      id: 'sticker_seashell',
      emoji: '🐚',
      title: 'Pastel Seashell',
      placeLabel: 'Moonlit Beach',
    ),
    PetCollectibleSticker(
      id: 'sticker_message_bottle',
      emoji: '🫧',
      title: 'Message in a Bottle',
      placeLabel: 'Moonlit Beach',
    ),
  ];

  static PetCollectibleSticker lookup(String id) {
    for (final s in catalog) {
      if (s.id == id) return s;
    }
    return PetCollectibleSticker(
      id: id,
      emoji: '✨',
      title: 'Postcard Keepsake',
      placeLabel: 'Adventure',
    );
  }
}

@immutable
class PetDiaryEntry {
  const PetDiaryEntry({
    required this.id,
    required this.coupleId,
    this.actorId,
    required this.eventType,
    required this.summary,
    required this.createdAt,
  });

  final String id;
  final String coupleId;
  final String? actorId;
  final String eventType;
  final String summary;
  final DateTime createdAt;

  String get emoji => switch (eventType) {
    'feed' => '🍑',
    'cuddle' => '🤗',
    'play' => '🧶',
    'tuck_in' => '🌙',
    'adventure_start' => '🎒',
    'adventure_claim' => '📮',
    'decor_buy' => '🏡',
    'evolve' => '✨',
    'minigame' => '🎮',
    'daily_wish' => '🌟',
    'badge' => '🏅',
    _ => '🐾',
  };

  factory PetDiaryEntry.fromJson(Map<String, dynamic> json) {
    return PetDiaryEntry(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      actorId: json['actor_id'] as String?,
      eventType: (json['event_type'] as String?) ?? 'cuddle',
      summary: (json['summary'] as String?)?.trim() ?? '',
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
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
    this.roomBackdrop = PetRoomBackdrop.sunnyWindow,
    this.ownedBackdrops = const ['sunny_window'],
    this.roomProps = const [],
    this.ownedProps = const [],
    this.careStreak = 0,
    this.lastStreakDate,
    this.adventureDestination,
    this.adventureStartedAt,
    this.adventureEndsAt,
    this.collectedStickers = const [],
    this.minigameLastPlayedAt,
    this.minigameHighScore = 0,
    this.unlockedBadges = const [],
    this.dailyWishDate,
    this.completedWishes = const [],
    this.ownedAccessories = const [],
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
  final PetRoomBackdrop roomBackdrop;
  final List<String> ownedBackdrops;
  final List<String> roomProps;
  final List<String> ownedProps;
  final int careStreak;
  final DateTime? lastStreakDate;
  final PetAdventureDestination? adventureDestination;
  final DateTime? adventureStartedAt;
  final DateTime? adventureEndsAt;
  final List<String> collectedStickers;
  final DateTime? minigameLastPlayedAt;
  final int minigameHighScore;
  final List<String> unlockedBadges;
  final DateTime? dailyWishDate;
  final List<String> completedWishes;
  final List<String> ownedAccessories;
  final DateTime? lastFedAt;
  final DateTime? lastCuddledAt;
  final DateTime? lastPlayedAt;
  final DateTime? lastTuckedAt;
  final String? lastCaredBy;
  final String? lastAction;
  final DateTime updatedAt;

  bool get isOnAdventure =>
      adventureDestination != null && adventureEndsAt != null;

  bool isAdventureReady({DateTime? now}) {
    if (!isOnAdventure) return false;
    final ref = (now ?? DateTime.now()).toUtc();
    return !adventureEndsAt!.toUtc().isAfter(ref);
  }

  Duration adventureRemaining({DateTime? now}) {
    if (!isOnAdventure) return Duration.zero;
    final ref = (now ?? DateTime.now()).toUtc();
    final diff = adventureEndsAt!.toUtc().difference(ref);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool ownsBackdrop(PetRoomBackdrop backdrop) =>
      backdrop == PetRoomBackdrop.sunnyWindow ||
      ownedBackdrops.contains(backdrop.dbValue);

  bool ownsProp(PetRoomProp prop) => ownedProps.contains(prop.dbValue);

  bool hasPropPlaced(PetRoomProp prop) => roomProps.contains(prop.dbValue);

  bool ownsAccessory(PetAccessory item) =>
      item.isUnlockedFor(xp, ownedAccessories: ownedAccessories);

  bool hasBadge(PetMilestoneBadge badge) =>
      unlockedBadges.contains(badge.dbValue);

  DateTime? lastActionTime(PetCareAction action) => switch (action) {
    PetCareAction.feed => lastFedAt,
    PetCareAction.cuddle => lastCuddledAt,
    PetCareAction.play => lastPlayedAt,
    PetCareAction.tuckIn => lastTuckedAt,
  };

  factory CouplePet.fromJson(Map<String, dynamic> json) {
    DateTime? parseTs(Object? v) =>
        v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toUtc() : null;

    // Postgres `date` columns (e.g. "2026-12-27") arrive without a timezone
    // suffix. `DateTime.tryParse("2026-12-27")` creates LOCAL midnight, so
    // calling `.toUtc()` in UTC+8 shifts it backward to the previous UTC day!
    // Parse calendar date strings directly as UTC midnight instead.
    DateTime? parseUtcDateOnly(Object? v) {
      if (v is! String || v.trim().isEmpty) return null;
      final clean = v.trim();
      if (!clean.contains('T') && !clean.contains(' ')) {
        final parts = clean.split('-');
        if (parts.length == 3) {
          final y = int.tryParse(parts[0]);
          final m = int.tryParse(parts[1]);
          final d = int.tryParse(parts[2]);
          if (y != null && m != null && d != null) {
            return DateTime.utc(y, m, d);
          }
        }
      }
      final parsed = DateTime.tryParse(clean)?.toUtc();
      if (parsed == null) return null;
      return DateTime.utc(parsed.year, parsed.month, parsed.day);
    }

    List<String> parseStringList(Object? v, {List<String> fallback = const []}) {
      if (v is List) {
        return List<String>.unmodifiable(
          v.whereType<String>().where((s) => s.isNotEmpty),
        );
      }
      return fallback;
    }

    final xp = (json['xp'] as num?)?.toInt() ?? 0;
    final ownedBackdrops = parseStringList(
      json['owned_backdrops'],
      fallback: const ['sunny_window'],
    );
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
      roomBackdrop: PetRoomBackdrop.fromDbValue(
        json['room_backdrop'] as String?,
      ),
      ownedBackdrops: ownedBackdrops.isEmpty
          ? const ['sunny_window']
          : ownedBackdrops,
      roomProps: parseStringList(json['room_props']),
      ownedProps: parseStringList(json['owned_props']),
      careStreak: (json['care_streak'] as num?)?.toInt() ?? 0,
      lastStreakDate: parseUtcDateOnly(json['last_streak_date']),
      adventureDestination: PetAdventureDestination.tryFromDbValue(
        json['adventure_destination'] as String?,
      ),
      adventureStartedAt: parseTs(json['adventure_started_at']),
      adventureEndsAt: parseTs(json['adventure_ends_at']),
      collectedStickers: parseStringList(json['collected_stickers']),
      minigameLastPlayedAt: parseTs(json['minigame_last_played_at']),
      minigameHighScore: (json['minigame_high_score'] as num?)?.toInt() ?? 0,
      unlockedBadges: parseStringList(json['unlocked_badges']),
      dailyWishDate: parseUtcDateOnly(json['daily_wish_date']),
      completedWishes: parseStringList(json['completed_wishes']),
      ownedAccessories: parseStringList(json['owned_accessories']),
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

@immutable
class PetDecorResult {
  const PetDecorResult({
    required this.ok,
    this.reason,
    this.purchased = false,
    this.equipped = false,
    this.price = 0,
    this.pet,
  });

  final bool ok;
  final String? reason;
  final bool purchased;
  final bool equipped;
  final int price;
  final CouplePet? pet;

  factory PetDecorResult.fromJson(Map<String, dynamic> json) {
    final petJson = json['pet'];
    return PetDecorResult(
      ok: json['ok'] == true,
      reason: json['reason'] as String?,
      purchased: json['purchased'] == true,
      equipped: json['equipped'] == true,
      price: (json['price'] as num?)?.toInt() ?? 0,
      pet: petJson is Map<String, dynamic> ? CouplePet.fromJson(petJson) : null,
    );
  }
}

@immutable
class PetAdventureClaimResult {
  const PetAdventureClaimResult({
    required this.ok,
    this.reason,
    this.remainingSeconds = 0,
    this.treatsAwarded = 0,
    this.xpGained = 0,
    this.destination,
    this.stickerId,
    this.isNewSticker = false,
    this.postcardNote,
    this.evolved = false,
    this.pet,
  });

  final bool ok;
  final String? reason;
  final int remainingSeconds;
  final int treatsAwarded;
  final int xpGained;
  final PetAdventureDestination? destination;
  final String? stickerId;
  final bool isNewSticker;
  final String? postcardNote;
  final bool evolved;
  final CouplePet? pet;

  factory PetAdventureClaimResult.fromJson(Map<String, dynamic> json) {
    final petJson = json['pet'];
    return PetAdventureClaimResult(
      ok: json['ok'] == true,
      reason: json['reason'] as String?,
      remainingSeconds: (json['remaining_seconds'] as num?)?.toInt() ?? 0,
      treatsAwarded: (json['treats_awarded'] as num?)?.toInt() ?? 0,
      xpGained: (json['xp_gained'] as num?)?.toInt() ?? 0,
      destination: PetAdventureDestination.tryFromDbValue(
        json['destination'] as String?,
      ),
      stickerId: json['sticker_id'] as String?,
      isNewSticker: json['is_new_sticker'] == true,
      postcardNote: json['postcard_note'] as String?,
      evolved: json['evolved'] == true,
      pet: petJson is Map<String, dynamic> ? CouplePet.fromJson(petJson) : null,
    );
  }
}

// -----------------------------------------------------------------------------
// Pet 3.0: Catch-the-Peach Mini-Game, Daily Wishes & Milestone Badges
// -----------------------------------------------------------------------------

enum PetDailyWish {
  petCuddle(
    dbValue: 'pet_cuddle',
    title: 'Give your pet a cuddle or feed',
    subtitle: 'Tap Feed or Cuddle above to make them smile',
    emoji: '🤗',
  ),
  dailyConnect(
    dbValue: 'daily_connect',
    title: 'Connect with your partner today',
    subtitle: 'Share a mood, love note, chat, or cozy check-in',
    emoji: '💌',
  );

  const PetDailyWish({
    required this.dbValue,
    required this.title,
    required this.subtitle,
    required this.emoji,
  });

  final String dbValue;
  final String title;
  final String subtitle;
  final String emoji;

  static PetDailyWish? tryFromDbValue(String? value) {
    for (final w in PetDailyWish.values) {
      if (w.dbValue == value) return w;
    }
    return null;
  }
}

enum PetMilestoneBadge {
  firstFriend(
    dbValue: 'first_friend',
    label: 'First Friend',
    emoji: '🐾',
    description: 'Play or fulfill a wish with your pet',
  ),
  streak7(
    dbValue: 'streak_7',
    label: '7-Day Streak',
    emoji: '🔥',
    description: 'Reach a 7-day care streak together',
  ),
  explorer5(
    dbValue: 'explorer_5',
    label: 'Explorer',
    emoji: '🧭',
    description: 'Collect 5 adventure stickers',
  ),
  gamer20(
    dbValue: 'gamer_20',
    label: 'Peach Catcher',
    emoji: '🍑',
    description: 'Score 20+ in Catch the Peach',
  );

  const PetMilestoneBadge({
    required this.dbValue,
    required this.label,
    required this.emoji,
    required this.description,
  });

  final String dbValue;
  final String label;
  final String emoji;
  final String description;

  static PetMilestoneBadge? tryFromDbValue(String? value) {
    for (final b in PetMilestoneBadge.values) {
      if (b.dbValue == value) return b;
    }
    return null;
  }
}

@immutable
class PetMinigameResult {
  const PetMinigameResult({
    required this.ok,
    this.reason,
    this.retryAfterSeconds = 0,
    this.score = 0,
    this.isNewHighScore = false,
    this.treatsAwarded = 0,
    this.xpGained = 0,
    this.evolved = false,
    this.newlyUnlockedBadges = const [],
    this.pet,
  });

  final bool ok;
  final String? reason;
  final int retryAfterSeconds;
  final int score;
  final bool isNewHighScore;
  final int treatsAwarded;
  final int xpGained;
  final bool evolved;
  final List<PetMilestoneBadge> newlyUnlockedBadges;
  final CouplePet? pet;

  factory PetMinigameResult.fromJson(Map<String, dynamic> json) {
    final petJson = json['pet'];
    final rawBadges = json['newly_unlocked_badges'];
    final badges = <PetMilestoneBadge>[];
    if (rawBadges is List) {
      for (final raw in rawBadges.whereType<String>()) {
        final badge = PetMilestoneBadge.tryFromDbValue(raw);
        if (badge != null) badges.add(badge);
      }
    }
    return PetMinigameResult(
      ok: json['ok'] == true,
      reason: json['reason'] as String?,
      retryAfterSeconds: (json['retry_after_seconds'] as num?)?.toInt() ?? 0,
      score: (json['score'] as num?)?.toInt() ?? 0,
      isNewHighScore: json['is_new_high_score'] == true,
      treatsAwarded: (json['treats_awarded'] as num?)?.toInt() ?? 0,
      xpGained: (json['xp_gained'] as num?)?.toInt() ?? 0,
      evolved: json['evolved'] == true,
      newlyUnlockedBadges: List.unmodifiable(badges),
      pet: petJson is Map<String, dynamic> ? CouplePet.fromJson(petJson) : null,
    );
  }
}

@immutable
class PetDailyWishResult {
  const PetDailyWishResult({
    required this.ok,
    this.reason,
    this.wish,
    this.treatsAwarded = 0,
    this.xpGained = 0,
    this.evolved = false,
    this.pet,
  });

  final bool ok;
  final String? reason;
  final PetDailyWish? wish;
  final int treatsAwarded;
  final int xpGained;
  final bool evolved;
  final CouplePet? pet;

  factory PetDailyWishResult.fromJson(Map<String, dynamic> json) {
    final petJson = json['pet'];
    return PetDailyWishResult(
      ok: json['ok'] == true,
      reason: json['reason'] as String?,
      wish: PetDailyWish.tryFromDbValue(json['wish_id'] as String?),
      treatsAwarded: (json['treats_awarded'] as num?)?.toInt() ?? 0,
      xpGained: (json['xp_gained'] as num?)?.toInt() ?? 0,
      evolved: json['evolved'] == true,
      pet: petJson is Map<String, dynamic> ? CouplePet.fromJson(petJson) : null,
    );
  }
}

/// Pure evolution, gentle decay (sleepy floor 20, never permadeath),
/// adventure timing, and cooldown math for Shared Couple Pet.
abstract final class CouplePetMath {
  static const Duration minigameCooldown = Duration(minutes: 30);

  /// Remaining cooldown seconds before Catch the Peach can award rewards again.
  static int remainingMinigameCooldownSeconds(CouplePet pet, {DateTime? now}) {
    final last = pet.minigameLastPlayedAt;
    if (last == null) return 0;
    final current = (now ?? DateTime.now()).toUtc();
    final unlockAt = last.toUtc().add(minigameCooldown);
    final diffMs = unlockAt.difference(current).inMilliseconds;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  /// Mirrors `complete_pet_minigame` server reward tiers (`>= 15` -> 2 treats).
  static int previewMinigameTreats(int score) => score >= 15 ? 2 : 1;

  /// Mirrors `complete_pet_minigame` server XP (`least(20, 6 + score / 3)`).
  static int previewMinigameXp(int score) {
    final clamped = score < 0 ? 0 : score;
    return (6 + (clamped ~/ 3)).clamp(6, 20);
  }

  static bool _isSameUtcDate(DateTime a, DateTime b) {
    final ua = a.toUtc();
    final ub = b.toUtc();
    return ua.year == ub.year && ua.month == ub.month && ua.day == ub.day;
  }

  /// Compares a UTC calendar date column (like `daily_wish_date` or
  /// `last_streak_date`) against [now] in UTC without shifting date-only values
  /// by the device's local timezone offset.
  static bool isUtcDateToday(DateTime? dateOnly, {DateTime? now}) {
    if (dateOnly == null) return false;
    final ref = (now ?? DateTime.now()).toUtc();
    final isLocalMidnightDateOnly =
        !dateOnly.isUtc &&
        dateOnly.hour == 0 &&
        dateOnly.minute == 0 &&
        dateOnly.second == 0 &&
        dateOnly.millisecond == 0 &&
        dateOnly.microsecond == 0;
    final normalized = isLocalMidnightDateOnly
        ? DateTime.utc(dateOnly.year, dateOnly.month, dateOnly.day)
        : dateOnly.toUtc();
    return normalized.year == ref.year &&
        normalized.month == ref.month &&
        normalized.day == ref.day;
  }

  static bool _isSameLocalDate(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  /// Whether [wish] has already been claimed on today's UTC day.
  static bool isWishClaimedToday(
    CouplePet pet,
    PetDailyWish wish, {
    DateTime? now,
  }) {
    if (!isUtcDateToday(pet.dailyWishDate, now: now)) return false;
    return pet.completedWishes.contains(wish.dbValue);
  }

  /// Count of daily wishes claimed on today's UTC day (`0..2`).
  static int dailyWishesClaimedCount(CouplePet pet, {DateTime? now}) {
    var count = 0;
    for (final w in PetDailyWish.values) {
      if (isWishClaimedToday(pet, w, now: now)) count++;
    }
    return count;
  }

  /// Live progress check for *"Give your pet a cuddle or feed"*.
  static bool isPetCuddleWishComplete(CouplePet pet, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    bool isToday(DateTime? ts) =>
        ts != null && (_isSameUtcDate(ts, ref) || _isSameLocalDate(ts, ref));
    return isToday(pet.lastCuddledAt) || isToday(pet.lastFedAt);
  }

  /// Friendly progress label for locked milestone badges.
  static String badgeProgressHint(CouplePet pet, PetMilestoneBadge badge) {
    return switch (badge) {
      PetMilestoneBadge.firstFriend =>
        pet.hasBadge(badge) ? 'Unlocked' : 'Play or claim a wish',
      PetMilestoneBadge.streak7 =>
        pet.hasBadge(badge)
            ? 'Unlocked'
            : '${pet.careStreak.clamp(0, 7)}/7 days',
      PetMilestoneBadge.explorer5 =>
        pet.hasBadge(badge)
            ? 'Unlocked'
            : '${pet.collectedStickers.length.clamp(0, 5)}/5 stickers',
      PetMilestoneBadge.gamer20 =>
        pet.hasBadge(badge)
            ? 'Best: ${pet.minigameHighScore}'
            : 'Best: ${pet.minigameHighScore}/20',
    };
  }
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

  /// Friendly adventure remaining countdown (e.g. `1h 42m left`, `12m left`, `Ready to claim!`).
  static String formatAdventureRemaining(Duration remaining) {
    if (remaining <= Duration.zero) return 'Ready to claim!';
    final totalMinutes = remaining.inMinutes;
    if (totalMinutes < 1) return '< 1m left';
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours > 0) {
      return minutes > 0 ? '${hours}h ${minutes}m left' : '${hours}h left';
    }
    return '${minutes}m left';
  }

  static String moodLabel(PetEffectiveStats stats) {
    if (stats.rest <= 35) return 'Sleepy & cozy 💤';
    if (stats.fullness <= 35) return 'Ready for a treat 🍑';
    if (stats.happiness <= 40) return 'Craving cuddles 💕';
    if (stats.isRadiant) return 'Over the moon ✨';
    return 'Happy & cozy 🌸';
  }

  /// Generates a cute contextual speech bubble when tapping the pet.
  static String tapSpeechBubble(
    CouplePet pet, {
    required String? myUserId,
    required String partnerName,
    required int tapIndex,
    DateTime? now,
  }) {
    final stats = effectiveStats(pet, now: now);
    final lines = <String>[];

    if (pet.isAdventureReady(now: now)) {
      lines.add('I’m back from ${pet.adventureDestination!.label} with a postcard! 📮');
    } else if (pet.isOnAdventure) {
      lines.add('Packing snacks for ${pet.adventureDestination!.label}! 🎒');
    }

    if (pet.lastCaredBy != null && pet.lastCaredBy != myUserId) {
      final act = PetCareAction.tryFromDbValue(pet.lastAction);
      if (act != null) {
        lines.add('$partnerName ${act.pastVerb} me earlier — so cozy! 💕');
      }
    }

    if (pet.careStreak >= 3) {
      lines.add('${pet.careStreak} days together! You two are the sweetest 🔥');
    }

    if (stats.fullness <= 45) {
      lines.add('My tummy rumbled… got a Peach Treat? 🍑');
    } else if (stats.rest <= 45) {
      lines.add('*yawn* Tuck me in for a little nap? 🌙');
    } else if (stats.happiness <= 45) {
      lines.add('More forehead boops & cuddles please! 🤗');
    }

    lines.addAll([
      'Hehe, that tickles! 💕',
      'I love our ${pet.roomBackdrop.label}! ✨',
      'Purring extra loud for you two 🌸',
    ]);

    return lines[tapIndex.abs() % lines.length];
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
    if (actor != null && pet.lastAction == 'minigame') {
      return '$actor played Catch the Peach with ${pet.name} $timeStr';
    }
    if (actor != null && pet.lastAction == 'adopted') {
      return '$actor adopted ${pet.name} $timeStr';
    }
    return '${pet.name} is keeping your space warm';
  }
}

// -----------------------------------------------------------------------------
// Living Pet Care Notification Scheduling Math (Strictly Honors Quiet Hours)
// -----------------------------------------------------------------------------

enum PetNotificationKind { hungry, cuddles, sleepy, adventureReturn }

@immutable
class PlannedPetNotification {
  const PlannedPetNotification({
    required this.id,
    required this.kind,
    required this.scheduledAt,
    required this.title,
    required this.body,
  });

  final int id;
  final PetNotificationKind kind;
  final DateTime scheduledAt;
  final String title;
  final String body;
}

abstract final class PetCareNotificationPlanner {
  static const int baseNotificationId = 60000;
  static const int maxPetNotifications = 4;
  static const int alertThreshold = 45;

  /// Shifts [localTime] forward out of `[quietStartHour, quietEndHour)` to
  /// `quietEndHour:05` so notifications never fire during Quiet Hours.
  static DateTime adjustForQuietHours(
    DateTime localTime, {
    required int quietStartHour,
    required int quietEndHour,
  }) {
    final start = quietStartHour % 24;
    final end = quietEndHour % 24;
    if (start == end) return localTime;
    if (!SweetNudgeScheduler.isHourInQuietWindow(
      localTime.hour,
      quietStartHour: start,
      quietEndHour: end,
    )) {
      return localTime;
    }

    // Advance to the next occurrence of quietEndHour:05.
    var candidate = DateTime(
      localTime.year,
      localTime.month,
      localTime.day,
      end,
      5,
    );
    if (!candidate.isAfter(localTime)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }

  /// Computes local schedule time when a stat decaying at [ratePerHour] from
  /// [storedStat] at [updatedAt] crosses `<= alertThreshold` (45).
  static DateTime _whenStatCrossesThreshold({
    required int storedStat,
    required double ratePerHour,
    required DateTime updatedAtLocal,
    required DateTime nowLocal,
  }) {
    final dropNeeded = storedStat - alertThreshold;
    if (dropNeeded <= 0) {
      return nowLocal.add(const Duration(minutes: 15));
    }
    final hoursUntil = dropNeeded / ratePerHour;
    final target = updatedAtLocal.add(
      Duration(minutes: (hoursUntil * 60).ceil()),
    );
    final minAllowed = nowLocal.add(const Duration(minutes: 15));
    return target.isAfter(minAllowed) ? target : minAllowed;
  }

  /// Plans all Living Pet Care local notifications for [pet] while strictly
  /// respecting [prefs] (`notificationsEnabled`, `petRemindersEnabled`, and
  /// Quiet Hours).
  static List<PlannedPetNotification> plan({
    required CouplePet pet,
    required DevicePreferences prefs,
    DateTime? now,
  }) {
    if (!prefs.notificationsEnabled || !prefs.petRemindersEnabled) {
      return const [];
    }

    final nowLocal = (now ?? DateTime.now()).toLocal();
    final updatedAtLocal = pet.updatedAt.toLocal();
    final quietStart = prefs.quietStartHour;
    final quietEnd = prefs.quietEndHour;
    final planned = <PlannedPetNotification>[];

    // 1. Hungry / needs food (fullness decays at 2.0/hr -> crosses <= 45)
    final hungryRaw = _whenStatCrossesThreshold(
      storedStat: pet.hunger,
      ratePerHour: 2.0,
      updatedAtLocal: updatedAtLocal,
      nowLocal: nowLocal,
    );
    final hungryAt = adjustForQuietHours(
      hungryRaw,
      quietStartHour: quietStart,
      quietEndHour: quietEnd,
    );
    planned.add(
      PlannedPetNotification(
        id: baseNotificationId + 0,
        kind: PetNotificationKind.hungry,
        scheduledAt: hungryAt,
        title: '${pet.name} is getting hungry 🍑',
        body: 'Drop by to share a Peach Treat before their tummy rumbles!',
      ),
    );

    // 2. Missing cuddles / low happiness (decays at 1.5/hr -> crosses <= 45)
    final cuddleRaw = _whenStatCrossesThreshold(
      storedStat: pet.happiness,
      ratePerHour: 1.5,
      updatedAtLocal: updatedAtLocal,
      nowLocal: nowLocal,
    );
    final cuddleAt = adjustForQuietHours(
      cuddleRaw,
      quietStartHour: quietStart,
      quietEndHour: quietEnd,
    );
    planned.add(
      PlannedPetNotification(
        id: baseNotificationId + 1,
        kind: PetNotificationKind.cuddles,
        scheduledAt: cuddleAt,
        title: '${pet.name} misses your cuddles 🤗',
        body: 'Give ${pet.name} a tiny cuddle or play session together 💕',
      ),
    );

    // 3. Sleepy / bedtime reminder (energy dips <= 45, or next evening 20:30)
    final energyDipRaw = _whenStatCrossesThreshold(
      storedStat: pet.energy,
      ratePerHour: 1.5,
      updatedAtLocal: updatedAtLocal,
      nowLocal: nowLocal,
    );
    var eveningBedtime = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
      20,
      30,
    );
    if (!eveningBedtime.isAfter(nowLocal.add(const Duration(minutes: 10)))) {
      eveningBedtime = eveningBedtime.add(const Duration(days: 1));
    }
    final sleepyRaw = energyDipRaw.isBefore(eveningBedtime)
        ? energyDipRaw
        : eveningBedtime;
    final sleepyAt = adjustForQuietHours(
      sleepyRaw,
      quietStartHour: quietStart,
      quietEndHour: quietEnd,
    );
    planned.add(
      PlannedPetNotification(
        id: baseNotificationId + 2,
        kind: PetNotificationKind.sleepy,
        scheduledAt: sleepyAt,
        title: '${pet.name} is getting sleepy 🌙',
        body: 'Tuck ${pet.name} in for sweet dreams and keep your care streak alive!',
      ),
    );

    // 4. Adventure return (exact adventure_ends_at, adjusted for Quiet Hours)
    if (pet.isOnAdventure && pet.adventureEndsAt != null) {
      final endsLocal = pet.adventureEndsAt!.toLocal();
      if (endsLocal.isAfter(nowLocal.add(const Duration(seconds: 30)))) {
        final returnAt = adjustForQuietHours(
          endsLocal,
          quietStartHour: quietStart,
          quietEndHour: quietEnd,
        );
        final dest = pet.adventureDestination!;
        planned.add(
          PlannedPetNotification(
            id: baseNotificationId + 3,
            kind: PetNotificationKind.adventureReturn,
            scheduledAt: returnAt,
            title: '${pet.name} returned from ${dest.label}! ${dest.emoji}',
            body: 'Open your postcard to claim +2 Peach Treats & a collectible sticker 📮',
          ),
        );
      }
    }

    return planned;
  }
}
