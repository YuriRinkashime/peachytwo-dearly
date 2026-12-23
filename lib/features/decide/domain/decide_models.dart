import 'dart:math';

import 'package:material_ui/material_ui.dart';

// -----------------------------------------------------------------------------
// 1. Categories & Presets
// -----------------------------------------------------------------------------

enum DecideCategory {
  food(
    dbValue: 'food',
    label: 'Food',
    filterLabel: 'Food',
    emoji: '🍜',
    emptyHint: 'Cravings, restaurants, or cozy recipes',
  ),
  movie(
    dbValue: 'movie',
    label: 'Movies & Shows',
    filterLabel: 'Movies',
    emoji: '🎬',
    emptyHint: 'Watchlist picks, comfort shows, or anime',
  ),
  date(
    dbValue: 'date',
    label: 'Date Nights',
    filterLabel: 'Date Nights',
    emoji: '🌙',
    emptyHint: 'Outings, stay-in nights, or mini adventures',
  );

  const DecideCategory({
    required this.dbValue,
    required this.label,
    required this.filterLabel,
    required this.emoji,
    required this.emptyHint,
  });

  final String dbValue;
  final String label;
  final String filterLabel;
  final String emoji;
  final String emptyHint;

  static DecideCategory fromDbValue(String? value) {
    for (final category in DecideCategory.values) {
      if (category.dbValue == value) return category;
    }
    return DecideCategory.date;
  }
}

abstract final class DecidePresets {
  static const List<String> vibeTags = [
    'Cozy',
    'Budget',
    'Fancy',
    'Quick',
    'Sweet',
    'Adventure',
  ];

  static const Map<DecideCategory, List<String>> emojisByCategory = {
    DecideCategory.food: ['🍜', '🍕', '🍣', '🌮', '🧋', '🥞', '🍰', '🍔'],
    DecideCategory.movie: ['🎬', '🍿', '✨', '📺', '🕵️', '🌌', '🧸', '🎞️'],
    DecideCategory.date: ['🌙', '🧺', '🕹️', '📚', '🕯️', '🎨', '🌸', '🎡'],
  };

  static List<String> emojisFor(DecideCategory category) =>
      emojisByCategory[category] ?? const ['✨'];
}

// -----------------------------------------------------------------------------
// 2. Domain Entities
// -----------------------------------------------------------------------------

@immutable
class DecideCard {
  const DecideCard({
    required this.id,
    required this.coupleId,
    required this.category,
    required this.title,
    this.subtitle,
    this.emoji = '✨',
    this.vibeTag,
    this.isPreset = false,
    this.isArchived = false,
    this.createdBy,
    required this.createdAt,
  });

  static const int maxTitleLength = 80;
  static const int maxSubtitleLength = 140;
  static const int maxVibeTagLength = 32;

  final String id;
  final String coupleId;
  final DecideCategory category;
  final String title;
  final String? subtitle;
  final String emoji;
  final String? vibeTag;
  final bool isPreset;
  final bool isArchived;
  final String? createdBy;
  final DateTime createdAt;

  bool get hasSubtitle => subtitle != null && subtitle!.trim().isNotEmpty;

  bool get hasVibeTag => vibeTag != null && vibeTag!.trim().isNotEmpty;

  factory DecideCard.fromJson(Map<String, dynamic> json) {
    final rawSubtitle = json['subtitle'] as String?;
    final rawVibe = json['vibe_tag'] as String?;
    final rawEmoji = json['emoji'] as String?;
    return DecideCard(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      category: DecideCategory.fromDbValue(json['category'] as String?),
      title: (json['title'] as String).trim(),
      subtitle: rawSubtitle?.trim().isEmpty == true ? null : rawSubtitle?.trim(),
      emoji: rawEmoji?.trim().isNotEmpty == true ? rawEmoji!.trim() : '✨',
      vibeTag: rawVibe?.trim().isEmpty == true ? null : rawVibe?.trim(),
      isPreset: (json['is_preset'] as bool?) ?? false,
      isArchived: (json['is_archived'] as bool?) ?? false,
      createdBy: json['created_by'] as String?,
      createdAt: _parseTimestamp(json['created_at']),
    );
  }

  DecideCard copyWith({
    DecideCategory? category,
    String? title,
    String? subtitle,
    bool clearSubtitle = false,
    String? emoji,
    String? vibeTag,
    bool clearVibeTag = false,
    bool? isPreset,
    bool? isArchived,
  }) {
    return DecideCard(
      id: id,
      coupleId: coupleId,
      category: category ?? this.category,
      title: title ?? this.title,
      subtitle: clearSubtitle ? null : (subtitle ?? this.subtitle),
      emoji: emoji ?? this.emoji,
      vibeTag: clearVibeTag ? null : (vibeTag ?? this.vibeTag),
      isPreset: isPreset ?? this.isPreset,
      isArchived: isArchived ?? this.isArchived,
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }
}

@immutable
class DecideSwipe {
  const DecideSwipe({
    required this.id,
    required this.coupleId,
    required this.cardId,
    required this.userId,
    required this.liked,
    required this.swipedAt,
  });

  final String id;
  final String coupleId;
  final String cardId;
  final String userId;
  final bool liked;
  final DateTime swipedAt;

  factory DecideSwipe.fromJson(Map<String, dynamic> json) {
    return DecideSwipe(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      cardId: json['card_id'] as String,
      userId: json['user_id'] as String,
      liked: (json['liked'] as bool?) ?? false,
      swipedAt: _parseTimestamp(json['swiped_at']),
    );
  }

  DecideSwipe copyWith({
    bool? liked,
    DateTime? swipedAt,
  }) {
    return DecideSwipe(
      id: id,
      coupleId: coupleId,
      cardId: cardId,
      userId: userId,
      liked: liked ?? this.liked,
      swipedAt: swipedAt ?? this.swipedAt,
    );
  }
}

@immutable
class DecideMatch {
  const DecideMatch({
    required this.id,
    required this.coupleId,
    required this.cardId,
    required this.matchedAt,
    this.isCompleted = false,
    this.completedAt,
  });

  final String id;
  final String coupleId;
  final String cardId;
  final DateTime matchedAt;
  final bool isCompleted;
  final DateTime? completedAt;

  factory DecideMatch.fromJson(Map<String, dynamic> json) {
    final completedRaw = json['completed_at'];
    return DecideMatch(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      cardId: json['card_id'] as String,
      matchedAt: _parseTimestamp(json['matched_at']),
      isCompleted: (json['is_completed'] as bool?) ?? false,
      completedAt: completedRaw == null ? null : _parseTimestamp(completedRaw),
    );
  }

  DecideMatch copyWith({
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return DecideMatch(
      id: id,
      coupleId: coupleId,
      cardId: cardId,
      matchedAt: matchedAt,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }
}

@immutable
class DecideSwipeResult {
  const DecideSwipeResult({
    required this.matched,
    this.matchId,
  });

  final bool matched;
  final String? matchId;

  factory DecideSwipeResult.fromRpc(Object? raw) {
    if (raw is Map) {
      final matched = raw['matched'] == true;
      final matchId = raw['match_id'] as String?;
      return DecideSwipeResult(matched: matched, matchId: matchId);
    }
    return const DecideSwipeResult(matched: false);
  }
}

@immutable
class DecideMatchEntry {
  const DecideMatchEntry({
    required this.match,
    required this.card,
  });

  final DecideMatch match;
  final DecideCard card;

  String get id => match.id;
  bool get isCompleted => match.isCompleted;
}

@immutable
class DecideUndoRecord {
  const DecideUndoRecord({
    required this.card,
    required this.liked,
    this.createdMatchId,
  });

  final DecideCard card;
  final bool liked;
  final String? createdMatchId;
}

// -----------------------------------------------------------------------------
// 3. Pure Queue Filtering, Match Resolution & Tiebreaker Helpers
// -----------------------------------------------------------------------------

abstract final class DecideQueueFilter {
  /// Builds the ordered swipe queue for [myUserId], excluding archived cards
  /// and cards the current user has already swiped.
  ///
  /// Custom ideas appear ahead of starter presets so newly added ideas surface
  /// right away, ordered newest-first within each group.
  static List<DecideCard> buildQueue({
    required List<DecideCard> cards,
    required List<DecideSwipe> swipes,
    required String? myUserId,
    DecideCategory? categoryFilter,
  }) {
    final swipedCardIds = <String>{
      if (myUserId != null)
        for (final swipe in swipes)
          if (swipe.userId == myUserId) swipe.cardId,
    };

    final queue = cards.where((card) {
      if (card.isArchived) return false;
      if (swipedCardIds.contains(card.id)) return false;
      if (categoryFilter != null && card.category != categoryFilter) {
        return false;
      }
      return true;
    }).toList();

    queue.sort((a, b) {
      if (a.isPreset != b.isPreset) return a.isPreset ? 1 : -1;
      final timeCmp = b.createdAt.compareTo(a.createdAt);
      if (timeCmp != 0) return timeCmp;
      return a.id.compareTo(b.id);
    });
    return queue;
  }

  /// Returns non-archived card IDs that [myUserId] passed (`liked == false`)
  /// in the active [categoryFilter] (or across all categories when `null`).
  static List<String> passedCardIds({
    required List<DecideCard> cards,
    required List<DecideSwipe> swipes,
    required String? myUserId,
    DecideCategory? categoryFilter,
  }) {
    if (myUserId == null) return const [];
    final eligibleCardIds = <String>{
      for (final card in cards)
        if (!card.isArchived &&
            (categoryFilter == null || card.category == categoryFilter))
          card.id,
    };
    return [
      for (final swipe in swipes)
        if (swipe.userId == myUserId &&
            !swipe.liked &&
            eligibleCardIds.contains(swipe.cardId))
          swipe.cardId,
    ];
  }

  /// Joins [matches] with [cards] and sorts active matches first (newest
  /// matched first), followed by completed matches (newest completed/matched
  /// first).
  static List<DecideMatchEntry> resolveMatches({
    required List<DecideMatch> matches,
    required List<DecideCard> cards,
  }) {
    final cardById = <String, DecideCard>{
      for (final card in cards) card.id: card,
    };
    final entries = <DecideMatchEntry>[];
    for (final match in matches) {
      final card = cardById[match.cardId];
      if (card != null) {
        entries.add(DecideMatchEntry(match: match, card: card));
      }
    }
    entries.sort((a, b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      return b.match.matchedAt.compareTo(a.match.matchedAt);
    });
    return entries;
  }
}

abstract final class TiebreakerPicker {
  static const int maxWheelSlices = 12;

  /// Selects a random index in `[0, count)` using [random].
  /// Throws [ArgumentError] if [count] <= 0.
  static int pickIndex(int count, {Random? random}) {
    if (count <= 0) {
      throw ArgumentError.value(count, 'count', 'Must be greater than 0');
    }
    return (random ?? Random()).nextInt(count);
  }

  /// Selects a random active (non-completed) match from [entries].
  /// Returns `null` if there are no active matches.
  static DecideMatchEntry? pickActiveMatch(
    List<DecideMatchEntry> entries, {
    Random? random,
  }) {
    final active = entries.where((e) => !e.isCompleted).toList();
    if (active.isEmpty) return null;
    final idx = pickIndex(active.length, random: random);
    return active[idx];
  }

  /// Returns up to [maxSlices] active (non-completed) matches for the
  /// tiebreaker wheel, gracefully sampling without duplicates when more exist.
  static List<DecideMatchEntry> sampleWheelEntries(
    List<DecideMatchEntry> entries, {
    int maxSlices = maxWheelSlices,
    Random? random,
  }) {
    if (maxSlices <= 0) return const [];
    final active = entries.where((e) => !e.isCompleted).toList();
    if (active.length <= maxSlices) return List.unmodifiable(active);

    final pool = List<DecideMatchEntry>.of(active);
    pool.shuffle(random ?? Random());
    return List.unmodifiable(pool.take(maxSlices).toList());
  }
}

DateTime _parseTimestamp(Object? value) {
  if (value is String && value.isNotEmpty) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed.toUtc();
  }
  return DateTime.now().toUtc();
}
