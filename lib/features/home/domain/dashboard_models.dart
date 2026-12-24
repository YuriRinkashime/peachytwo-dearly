import 'package:material_ui/material_ui.dart';

import '../../onboarding/domain/couple_models.dart';

// -----------------------------------------------------------------------------
// 1. Live Mood & Status Pills
// -----------------------------------------------------------------------------

@immutable
class MoodPreset {
  const MoodPreset({
    required this.emoji,
    required this.label,
  });

  static const int maxCustomLabelLength = 30;
  static const List<String> customEmojiChoices = [
    '💭',
    '✨',
    '🥰',
    '🍓',
    '🎵',
    '🌧️',
    '🔥',
    '🌸',
  ];

  final String emoji;
  final String label;

  String get displayText => '$label $emoji';

  /// Validates a custom mood label (1..30 trimmed characters).
  static String? validateCustomMood(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Enter a mood up to 30 characters.';
    if (trimmed.length > maxCustomLabelLength) {
      return 'Keep custom mood within $maxCustomLabelLength characters.';
    }
    return null;
  }

  static bool isPresetLabel(String? label) {
    if (label == null) return false;
    return presets.any((p) => p.label == label);
  }

  static const List<MoodPreset> presets = [
    MoodPreset(emoji: '🥺', label: 'Missing you'),
    MoodPreset(emoji: '🫂', label: 'Need cuddles'),
    MoodPreset(emoji: '💻', label: 'Busy working'),
    MoodPreset(emoji: '☕', label: 'Craving coffee'),
    MoodPreset(emoji: '✨', label: 'Happy & cozy'),
    MoodPreset(emoji: '😴', label: 'Sleepy'),
    MoodPreset(emoji: '💭', label: 'Thinking of you'),
    MoodPreset(emoji: '🍜', label: 'Hungry'),
  ];
}

@immutable
class PartnerStatus {
  const PartnerStatus({
    required this.userId,
    required this.coupleId,
    required this.moodEmoji,
    required this.moodLabel,
    this.statusNote,
    this.partnerReaction,
    required this.updatedAt,
  });

  static const int maxNoteLength = 80;
  static const List<String> quickNoteReactions = ['❤️', '🥺', '🫂', '😂', '✨'];

  final String userId;
  final String coupleId;
  final String moodEmoji;
  final String moodLabel;
  final String? statusNote;
  final String? partnerReaction;
  final DateTime updatedAt;

  String get moodPill => '$moodLabel $moodEmoji';

  bool get hasNote => statusNote != null && statusNote!.trim().isNotEmpty;
  bool get hasPartnerReaction =>
      partnerReaction != null && partnerReaction!.trim().isNotEmpty;

  factory PartnerStatus.fromJson(Map<String, dynamic> json) {
    final rawNote = json['status_note'] as String?;
    final rawReaction = json['partner_reaction'] as String?;
    return PartnerStatus(
      userId: json['user_id'] as String,
      coupleId: json['couple_id'] as String,
      moodEmoji: (json['mood_emoji'] as String?)?.trim().isNotEmpty == true
          ? (json['mood_emoji'] as String).trim()
          : '✨',
      moodLabel: (json['mood_label'] as String?)?.trim().isNotEmpty == true
          ? (json['mood_label'] as String).trim()
          : 'Happy & cozy',
      statusNote: rawNote?.trim().isEmpty == true ? null : rawNote?.trim(),
      partnerReaction: rawReaction?.trim().isEmpty == true
          ? null
          : rawReaction?.trim(),
      updatedAt: _parseTimestamp(json['updated_at']),
    );
  }

  PartnerStatus copyWith({
    String? moodEmoji,
    String? moodLabel,
    String? statusNote,
    bool clearStatusNote = false,
    String? partnerReaction,
    bool clearPartnerReaction = false,
    DateTime? updatedAt,
  }) {
    return PartnerStatus(
      userId: userId,
      coupleId: coupleId,
      moodEmoji: moodEmoji ?? this.moodEmoji,
      moodLabel: moodLabel ?? this.moodLabel,
      statusNote: clearStatusNote ? null : (statusNote ?? this.statusNote),
      partnerReaction: clearPartnerReaction
          ? null
          : (partnerReaction ?? this.partnerReaction),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

// -----------------------------------------------------------------------------
// 2. Smart Couple-Type Countdowns & Countdown Math
// -----------------------------------------------------------------------------

abstract final class CountdownMath {
  /// Strips time components so comparisons operate strictly on calendar days.
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Signed calendar-day delta from [now] to [targetDate].
  ///
  /// Positive = future days remaining, `0` = today, negative = days elapsed.
  static int daysUntil(DateTime targetDate, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final target = dateOnly(targetDate);
    return target.difference(today).inDays;
  }

  /// 1-indexed count of days together since [anniversaryDate] (Day 1 = the
  /// anniversary date itself). Returns `null` if [anniversaryDate] is null or
  /// still in the future.
  static int? daysTogether(DateTime? anniversaryDate, {DateTime? now}) {
    if (anniversaryDate == null) return null;
    final today = dateOnly(now ?? DateTime.now());
    final start = dateOnly(anniversaryDate);
    final diff = today.difference(start).inDays;
    if (diff < 0) return null;
    return diff + 1;
  }

  /// Calendar days until the next occurrence of [anniversaryDate].
  ///
  /// Handles Feb 29 anniversaries gracefully in non-leap years by clamping to
  /// Feb 28. Returns `0` when today is the anniversary.
  static int daysUntilNextAnniversary(
    DateTime anniversaryDate, {
    DateTime? now,
  }) {
    final today = dateOnly(now ?? DateTime.now());
    final start = dateOnly(anniversaryDate);
    if (start.isAfter(today)) {
      return start.difference(today).inDays;
    }

    var candidate = _safeCalendarDate(today.year, start.month, start.day);
    if (candidate.isBefore(today)) {
      candidate = _safeCalendarDate(today.year + 1, start.month, start.day);
    }
    return candidate.difference(today).inDays;
  }

  /// Human-friendly badge label for a countdown target date.
  static String formatDaysBadge(DateTime targetDate, {DateTime? now}) {
    final delta = daysUntil(targetDate, now: now);
    if (delta == 0) return 'Today!';
    if (delta == 1) return 'Tomorrow';
    if (delta > 1) return 'In $delta days';
    if (delta == -1) return 'Yesterday';
    return '${delta.abs()} days ago';
  }

  /// Picks the featured countdown: primary first, otherwise soonest upcoming,
  /// otherwise most recent past countdown.
  static CoupleCountdown? selectFeatured(
    List<CoupleCountdown> countdowns, {
    DateTime? now,
  }) {
    if (countdowns.isEmpty) return null;
    for (final item in countdowns) {
      if (item.isPrimary) return item;
    }
    final today = dateOnly(now ?? DateTime.now());
    final upcoming = countdowns
        .where((c) => !dateOnly(c.targetDate).isBefore(today))
        .toList()
      ..sort((a, b) => a.targetDate.compareTo(b.targetDate));
    if (upcoming.isNotEmpty) return upcoming.first;

    final past = [...countdowns]
      ..sort((a, b) => b.targetDate.compareTo(a.targetDate));
    return past.first;
  }

  static DateTime _safeCalendarDate(int year, int month, int day) {
    final lastDayOfMonth = DateTime(year, month + 1, 0).day;
    final clampedDay = day > lastDayOfMonth ? lastDayOfMonth : day;
    return DateTime(year, month, clampedDay);
  }
}

@immutable
class CoupleCountdown {
  const CoupleCountdown({
    required this.id,
    required this.coupleId,
    required this.title,
    required this.targetDate,
    this.iconEmoji = '💕',
    this.isPrimary = false,
    this.createdBy,
    required this.createdAt,
  });

  static const int maxTitleLength = 80;

  static const List<String> iconPresets = [
    '💕',
    '✈️',
    '🎂',
    '💍',
    '🏖️',
    '🍓',
    '🎉',
    '🏡',
  ];

  final String id;
  final String coupleId;
  final String title;
  final DateTime targetDate;
  final String iconEmoji;
  final bool isPrimary;
  final String? createdBy;
  final DateTime createdAt;

  int daysRemaining({DateTime? now}) =>
      CountdownMath.daysUntil(targetDate, now: now);

  String badgeLabel({DateTime? now}) =>
      CountdownMath.formatDaysBadge(targetDate, now: now);

  factory CoupleCountdown.fromJson(Map<String, dynamic> json) {
    return CoupleCountdown(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      title: (json['title'] as String).trim(),
      targetDate: _parseDateOnly(json['target_date']),
      iconEmoji: (json['icon_emoji'] as String?)?.trim().isNotEmpty == true
          ? (json['icon_emoji'] as String).trim()
          : '💕',
      isPrimary: (json['is_primary'] as bool?) ?? false,
      createdBy: json['created_by'] as String?,
      createdAt: _parseTimestamp(json['created_at']),
    );
  }

  CoupleCountdown copyWith({
    String? title,
    DateTime? targetDate,
    String? iconEmoji,
    bool? isPrimary,
  }) {
    return CoupleCountdown(
      id: id,
      coupleId: coupleId,
      title: title ?? this.title,
      targetDate: targetDate ?? this.targetDate,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      isPrimary: isPrimary ?? this.isPrimary,
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }
}

extension CoupleTypeCountdownCopyX on CoupleType {
  String get defaultCountdownTitle => switch (this) {
    CoupleType.longDistance => 'Next Visit',
    CoupleType.dating => 'Date Night',
    CoupleType.livingTogether => 'Weekend Getaway',
    CoupleType.engagedMarried => 'Anniversary Trip',
  };

  String get defaultCountdownEmoji => switch (this) {
    CoupleType.longDistance => '✈️',
    CoupleType.dating => '🍓',
    CoupleType.livingTogether => '🏡',
    CoupleType.engagedMarried => '💍',
  };

  String get countdownHeroPrompt => switch (this) {
    CoupleType.longDistance => 'Days Until Next Visit',
    CoupleType.dating => 'Our Story & Countdowns',
    CoupleType.livingTogether => 'Days Together & Plans',
    CoupleType.engagedMarried => 'Forever Together',
  };
}

// -----------------------------------------------------------------------------
// 3. Sticky Love Notes
// -----------------------------------------------------------------------------

enum LoveNoteTint {
  blush(
    dbValue: 'blush',
    label: 'Blush',
    lightFill: Color(0xFFFFE8EE),
    lightBorder: Color(0xFFF6C6D5),
    darkFill: Color(0xFF472C3A),
    darkBorder: Color(0xFF6B4356),
  ),
  peach(
    dbValue: 'peach',
    label: 'Peach',
    lightFill: Color(0xFFFFEDE2),
    lightBorder: Color(0xFFF9CFB9),
    darkFill: Color(0xFF47332A),
    darkBorder: Color(0xFF6D4E40),
  ),
  butter(
    dbValue: 'butter',
    label: 'Butter',
    lightFill: Color(0xFFFFF6D9),
    lightBorder: Color(0xFFF3E2A9),
    darkFill: Color(0xFF433C28),
    darkBorder: Color(0xFF655A3C),
  ),
  mint(
    dbValue: 'mint',
    label: 'Mint',
    lightFill: Color(0xFFE7F5E8),
    lightBorder: Color(0xFFC5E3C9),
    darkFill: Color(0xFF283E30),
    darkBorder: Color(0xFF3E614B),
  ),
  lavender(
    dbValue: 'lavender',
    label: 'Lavender',
    lightFill: Color(0xFFF1E9FF),
    lightBorder: Color(0xFFD9C7FA),
    darkFill: Color(0xFF382D4E),
    darkBorder: Color(0xFF574778),
  );

  const LoveNoteTint({
    required this.dbValue,
    required this.label,
    required this.lightFill,
    required this.lightBorder,
    required this.darkFill,
    required this.darkBorder,
  });

  final String dbValue;
  final String label;
  final Color lightFill;
  final Color lightBorder;
  final Color darkFill;
  final Color darkBorder;

  Color fillFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkFill : lightFill;

  Color borderFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkBorder : lightBorder;

  static LoveNoteTint fromDbValue(String? value) {
    for (final tint in LoveNoteTint.values) {
      if (tint.dbValue == value) return tint;
    }
    return LoveNoteTint.blush;
  }
}

@immutable
class LoveNote {
  const LoveNote({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.content,
    this.paperTint = LoveNoteTint.blush,
    this.isHearted = false,
    required this.createdAt,
  });

  static const int maxContentLength = 240;

  final String id;
  final String coupleId;
  final String authorId;
  final String content;
  final LoveNoteTint paperTint;
  final bool isHearted;
  final DateTime createdAt;

  bool isAuthoredBy(String? userId) => userId != null && authorId == userId;

  factory LoveNote.fromJson(Map<String, dynamic> json) {
    return LoveNote(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      authorId: json['author_id'] as String,
      content: (json['content'] as String).trim(),
      paperTint: LoveNoteTint.fromDbValue(json['paper_tint'] as String?),
      isHearted: (json['is_hearted'] as bool?) ?? false,
      createdAt: _parseTimestamp(json['created_at']),
    );
  }

  LoveNote copyWith({
    String? content,
    LoveNoteTint? paperTint,
    bool? isHearted,
  }) {
    return LoveNote(
      id: id,
      coupleId: coupleId,
      authorId: authorId,
      content: content ?? this.content,
      paperTint: paperTint ?? this.paperTint,
      isHearted: isHearted ?? this.isHearted,
      createdAt: createdAt,
    );
  }
}

// -----------------------------------------------------------------------------
// 4. Shared Quick-List
// -----------------------------------------------------------------------------

enum SharedListCategory {
  errands(dbValue: 'errands', label: 'Errands', emoji: '🧺'),
  groceries(dbValue: 'groceries', label: 'Groceries', emoji: '🍓'),
  dateIdeas(dbValue: 'date_ideas', label: 'Date Ideas', emoji: '✨');

  const SharedListCategory({
    required this.dbValue,
    required this.label,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String emoji;

  static SharedListCategory fromDbValue(String? value) {
    for (final category in SharedListCategory.values) {
      if (category.dbValue == value) return category;
    }
    return SharedListCategory.errands;
  }
}

@immutable
class SharedListItem {
  const SharedListItem({
    required this.id,
    required this.coupleId,
    required this.title,
    this.category = SharedListCategory.errands,
    this.isDone = false,
    this.createdBy,
    this.completedBy,
    required this.createdAt,
  });

  static const int maxTitleLength = 120;

  final String id;
  final String coupleId;
  final String title;
  final SharedListCategory category;
  final bool isDone;
  final String? createdBy;
  final String? completedBy;
  final DateTime createdAt;

  factory SharedListItem.fromJson(Map<String, dynamic> json) {
    return SharedListItem(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      title: (json['title'] as String).trim(),
      category: SharedListCategory.fromDbValue(json['category'] as String?),
      isDone: (json['is_done'] as bool?) ?? false,
      createdBy: json['created_by'] as String?,
      completedBy: json['completed_by'] as String?,
      createdAt: _parseTimestamp(json['created_at']),
    );
  }

  SharedListItem copyWith({
    String? title,
    SharedListCategory? category,
    bool? isDone,
    String? completedBy,
    bool clearCompletedBy = false,
  }) {
    return SharedListItem(
      id: id,
      coupleId: coupleId,
      title: title ?? this.title,
      category: category ?? this.category,
      isDone: isDone ?? this.isDone,
      createdBy: createdBy,
      completedBy: clearCompletedBy ? null : (completedBy ?? this.completedBy),
      createdAt: createdAt,
    );
  }
}

// -----------------------------------------------------------------------------
// Date / Time Helpers
// -----------------------------------------------------------------------------

DateTime _parseDateOnly(Object? value) {
  if (value is String && value.isNotEmpty) {
    final datePart = value.length >= 10 ? value.substring(0, 10) : value;
    final parts = datePart.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        return DateTime(y, m, d);
      }
    }
    final parsed = DateTime.tryParse(value);
    if (parsed != null) {
      return DateTime(parsed.year, parsed.month, parsed.day);
    }
  }
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

DateTime _parseTimestamp(Object? value) {
  if (value is String && value.isNotEmpty) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed.toUtc();
  }
  return DateTime.now().toUtc();
}

String formatShortDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

String formatRelativeTime(DateTime timestamp, {DateTime? now}) {
  final reference = (now ?? DateTime.now()).toUtc();
  final diff = reference.difference(timestamp.toUtc());
  if (diff.inSeconds < 45) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return formatShortDate(timestamp.toLocal());
}
