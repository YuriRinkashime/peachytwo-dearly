import 'package:flutter/foundation.dart';

import '../../../core/notifications/sweet_nudge_scheduler.dart';
import '../../home/domain/dashboard_models.dart';

@immutable
class NextMonthsaryInfo {
  const NextMonthsaryInfo({
    required this.monthNumber,
    required this.targetDate,
    required this.daysUntil,
  });

  final int monthNumber;
  final DateTime targetDate;
  final int daysUntil;

  bool get isToday => daysUntil == 0;
}

@immutable
class MonthsaryReminderPlan {
  const MonthsaryReminderPlan({
    required this.id,
    required this.scheduledAt,
    required this.title,
    required this.body,
    required this.daysBefore,
    required this.monthNumber,
  });

  final int id;
  final DateTime scheduledAt;
  final String title;
  final String body;
  final int daysBefore;
  final int monthNumber;
}

abstract final class MonthsaryMath {
  static const int reminderBaseNotificationId = 1500;
  static const int maxMonthsaryReminders = 6;

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Calculates the exact calendar date for [monthNumber] (1-indexed) after
  /// [anniversaryDate], clamping day-of-month cleanly for short months (e.g.
  /// Jan 31 -> Feb 28/29 for Month 1, Mar 31 for Month 2).
  static DateTime dateForMonthNumber(
    DateTime anniversaryDate,
    int monthNumber,
  ) {
    final safeMonth = monthNumber < 1 ? 1 : monthNumber;
    final totalMonths = (anniversaryDate.month - 1) + safeMonth;
    final year = anniversaryDate.year + (totalMonths ~/ 12);
    final month = (totalMonths % 12) + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    final day = anniversaryDate.day > lastDay ? lastDay : anniversaryDate.day;
    return DateTime(year, month, day);
  }

  /// Returns the smallest `monthNumber >= 1` whose date is today or in the
  /// future relative to [now].
  static int upcomingMonthNumber(DateTime anniversaryDate, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final start = dateOnly(anniversaryDate);
    if (start.isAfter(today)) return 1;

    var estimate =
        (today.year - start.year) * 12 + (today.month - start.month);
    if (estimate < 1) estimate = 1;

    // Walk backward if estimate overshot, then forward until target >= today.
    while (estimate > 1 &&
        !dateForMonthNumber(start, estimate - 1).isBefore(today)) {
      estimate--;
    }
    while (dateForMonthNumber(start, estimate).isBefore(today)) {
      estimate++;
    }
    return estimate;
  }

  static NextMonthsaryInfo nextMonthsary(
    DateTime anniversaryDate, {
    DateTime? now,
  }) {
    final today = dateOnly(now ?? DateTime.now());
    final monthNumber = upcomingMonthNumber(anniversaryDate, now: today);
    final targetDate = dateForMonthNumber(anniversaryDate, monthNumber);
    final daysUntil = targetDate.difference(today).inDays;
    return NextMonthsaryInfo(
      monthNumber: monthNumber,
      targetDate: targetDate,
      daysUntil: daysUntil,
    );
  }

  static int daysUntilNextAnniversary(
    DateTime anniversaryDate, {
    DateTime? now,
  }) => CountdownMath.daysUntilNextAnniversary(anniversaryDate, now: now);

  /// Returns ascending month numbers (`Month 1`, `Month 2`, `Month 3`...).
  static List<int> buildMonthSelectorOrder(int highestMonth) {
    final maxMonth = highestMonth < 1 ? 1 : highestMonth;
    return [for (var m = 1; m <= maxMonth; m++) m];
  }

  static String ordinal(int n) {
    final mod100 = n % 100;
    if (mod100 >= 11 && mod100 <= 13) return '${n}th';
    return switch (n % 10) {
      1 => '${n}st',
      2 => '${n}nd',
      3 => '${n}rd',
      _ => '${n}th',
    };
  }

  /// Picks a cozy morning hour (default 9 AM) that respects Quiet Hours.
  static int preferredMorningHour({
    required int quietStartHour,
    required int quietEndHour,
    int preferred = 9,
  }) {
    final active = SweetNudgeScheduler.activeHours(
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
    );
    if (active.isEmpty) return preferred;
    for (final h in active) {
      if (h >= preferred) return h;
    }
    return active.first;
  }

  /// Plans Monthsary local reminders (3 days before, 1 day before, and morning
  /// of Monthsary) while strictly respecting Quiet Hours and skipping past
  /// times.
  static List<MonthsaryReminderPlan> planReminders({
    required DateTime anniversaryDate,
    required int quietStartHour,
    required int quietEndHour,
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final hour = preferredMorningHour(
      quietStartHour: quietStartHour,
      quietEndHour: quietEndHour,
    );
    final upcoming = upcomingMonthNumber(anniversaryDate, now: reference);
    final plans = <MonthsaryReminderPlan>[];
    var idCursor = reminderBaseNotificationId;

    // Schedule for upcoming month and the following month so reminders stay
    // fresh even if the app isn't opened for a few weeks.
    for (var offset = 0; offset < 2; offset++) {
      final monthNum = upcoming + offset;
      final target = dateForMonthNumber(anniversaryDate, monthNum);
      final label = '${ordinal(monthNum)} Monthsary';

      final candidates = <(int, String, String)>[
        (
          3,
          '$label in 3 days! 🎀',
          'Start jotting down gift links, plans, or sweet ideas in your Monthsary Hub.',
        ),
        (
          1,
          'Tomorrow is your $label! 🍓',
          'Check your shared to-do list and get ready to celebrate Month $monthNum together.',
        ),
        (
          0,
          'Happy $label! 💕🎉',
          'Month $monthNum together! Don’t forget to snap a proof photo for your Monthsary Hub.',
        ),
      ];

      for (final (daysBefore, title, body) in candidates) {
        if (plans.length >= maxMonthsaryReminders) break;
        final fireDay = target.subtract(Duration(days: daysBefore));
        final fireAt = DateTime(
          fireDay.year,
          fireDay.month,
          fireDay.day,
          hour,
          0,
        );
        if (!fireAt.isAfter(reference.add(const Duration(minutes: 1)))) {
          continue;
        }
        plans.add(
          MonthsaryReminderPlan(
            id: idCursor++,
            scheduledAt: fireAt,
            title: title,
            body: body,
            daysBefore: daysBefore,
            monthNumber: monthNum,
          ),
        );
      }
    }

    plans.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return plans;
  }
}

enum MonthsaryItemType {
  giftLink(
    dbValue: 'gift_link',
    label: 'Gift Link',
    emoji: '🔗',
    isGift: true,
  ),
  giftCard(
    dbValue: 'gift_card',
    label: 'Gift Card / Voucher',
    emoji: '🎟️',
    isGift: true,
  ),
  giftPhoto(
    dbValue: 'gift_photo',
    label: 'Gift Photo',
    emoji: '🎁',
    isGift: true,
  ),
  giftNote(
    dbValue: 'gift_note',
    label: 'Surprise Note',
    emoji: '💌',
    isGift: true,
  ),
  proofPhoto(
    dbValue: 'proof_photo',
    label: 'Proof Photo',
    emoji: '📸',
    isGift: false,
  ),
  todo(dbValue: 'todo', label: 'To-Do', emoji: '✅', isGift: false),
  idea(dbValue: 'idea', label: 'Idea', emoji: '💡', isGift: false);

  const MonthsaryItemType({
    required this.dbValue,
    required this.label,
    required this.emoji,
    required this.isGift,
  });

  final String dbValue;
  final String label;
  final String emoji;
  final bool isGift;

  static const List<MonthsaryItemType> giftTypes = [
    giftLink,
    giftCard,
    giftPhoto,
    giftNote,
  ];

  static MonthsaryItemType fromDbValue(String? value) {
    for (final t in MonthsaryItemType.values) {
      if (t.dbValue == value) return t;
    }
    return MonthsaryItemType.idea;
  }
}

@immutable
class MonthsaryEntry {
  const MonthsaryEntry({
    required this.id,
    required this.coupleId,
    required this.monthNumber,
    required this.targetDate,
    this.planSummary = '',
    this.ideasNotes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  static const int maxPlanLength = 400;
  static const int maxIdeasLength = 600;

  final String id;
  final String coupleId;
  final int monthNumber;
  final DateTime targetDate;
  final String planSummary;
  final String ideasNotes;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory MonthsaryEntry.fromJson(Map<String, dynamic> json) {
    return MonthsaryEntry(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      monthNumber: (json['month_number'] as num).toInt(),
      targetDate: _parseDateOnly(json['target_date']),
      planSummary: (json['plan_summary'] as String?) ?? '',
      ideasNotes: (json['ideas_notes'] as String?) ?? '',
      createdAt: _parseTimestamp(json['created_at']),
      updatedAt: _parseTimestamp(json['updated_at']),
    );
  }

  MonthsaryEntry copyWith({
    DateTime? targetDate,
    String? planSummary,
    String? ideasNotes,
    DateTime? updatedAt,
  }) {
    return MonthsaryEntry(
      id: id,
      coupleId: coupleId,
      monthNumber: monthNumber,
      targetDate: targetDate ?? this.targetDate,
      planSummary: planSummary ?? this.planSummary,
      ideasNotes: ideasNotes ?? this.ideasNotes,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

@immutable
class MonthsaryItem {
  const MonthsaryItem({
    required this.id,
    required this.entryId,
    required this.coupleId,
    required this.itemType,
    required this.title,
    this.url,
    this.storagePath,
    this.note,
    this.isDone = false,
    this.createdBy,
    required this.createdAt,
    this.isHiddenUntilDay = false,
    this.revealedEarlyAt,
    this.isLockedSurprise = false,
    this.unlockDate,
    this.creatorNickname,
  });

  static const int maxTitleLength = 120;
  static const int maxUrlLength = 500;
  static const int maxNoteLength = 240;

  final String id;
  final String entryId;
  final String coupleId;
  final MonthsaryItemType itemType;
  final String title;
  final String? url;
  final String? storagePath;
  final String? note;
  final bool isDone;
  final String? createdBy;
  final DateTime createdAt;
  final bool isHiddenUntilDay;
  final DateTime? revealedEarlyAt;
  final bool isLockedSurprise;
  final DateTime? unlockDate;
  final String? creatorNickname;

  bool isCreatedBy(String? userId) =>
      userId != null && createdBy != null && createdBy == userId;

  bool isBeforeUnlockDate(DateTime fallbackTargetDate, {DateTime? now}) {
    final today = MonthsaryMath.dateOnly(now ?? DateTime.now());
    final unlock = MonthsaryMath.dateOnly(unlockDate ?? fallbackTargetDate);
    return today.isBefore(unlock);
  }

  /// True when the current viewer is the partner and the gift is still locked
  /// until Monthsary Day (server-masked via `get_monthsary_items_for_entry`).
  bool isLockedForViewer({
    required DateTime targetDate,
    required String? currentUserId,
    DateTime? now,
  }) {
    if (isLockedSurprise) return true;
    if (!isHiddenUntilDay || revealedEarlyAt != null) return false;
    if (isCreatedBy(currentUserId)) return false;
    return isBeforeUnlockDate(targetDate, now: now);
  }

  /// True when the current viewer created this hidden gift and Monthsary Day
  /// has not arrived yet (nor was it revealed early).
  bool isHiddenCreatorPreview({
    required DateTime targetDate,
    required String? currentUserId,
    DateTime? now,
  }) {
    if (!isHiddenUntilDay || revealedEarlyAt != null) return false;
    if (!isCreatedBy(currentUserId)) return false;
    return isBeforeUnlockDate(targetDate, now: now);
  }

  factory MonthsaryItem.fromJson(Map<String, dynamic> json) {
    final rawUrl = json['url'] as String?;
    final rawPath = json['storage_path'] as String?;
    final rawNote = json['note'] as String?;
    final rawCreator = json['creator_nickname'] as String?;
    final rawRevealed = json['revealed_early_at'];
    final rawUnlock = json['unlock_date'];
    return MonthsaryItem(
      id: json['id'] as String,
      entryId: json['entry_id'] as String,
      coupleId: json['couple_id'] as String,
      itemType: MonthsaryItemType.fromDbValue(json['item_type'] as String?),
      title: (json['title'] as String? ?? '').trim(),
      url: rawUrl?.trim().isEmpty == true ? null : rawUrl?.trim(),
      storagePath: rawPath?.trim().isEmpty == true ? null : rawPath?.trim(),
      note: rawNote?.trim().isEmpty == true ? null : rawNote?.trim(),
      isDone: (json['is_done'] as bool?) ?? false,
      createdBy: json['created_by'] as String?,
      createdAt: _parseTimestamp(json['created_at']),
      isHiddenUntilDay: (json['is_hidden_until_day'] as bool?) ?? false,
      revealedEarlyAt: rawRevealed is String && rawRevealed.isNotEmpty
          ? DateTime.tryParse(rawRevealed)?.toUtc()
          : null,
      isLockedSurprise: (json['is_locked_surprise'] as bool?) ?? false,
      unlockDate: rawUnlock is String && rawUnlock.isNotEmpty
          ? _parseDateOnly(rawUnlock)
          : null,
      creatorNickname: rawCreator?.trim().isEmpty == true
          ? null
          : rawCreator?.trim(),
    );
  }

  MonthsaryItem copyWith({
    String? title,
    String? url,
    String? note,
    bool? isDone,
    bool? isHiddenUntilDay,
    DateTime? revealedEarlyAt,
    bool? isLockedSurprise,
    DateTime? unlockDate,
    String? creatorNickname,
  }) {
    return MonthsaryItem(
      id: id,
      entryId: entryId,
      coupleId: coupleId,
      itemType: itemType,
      title: title ?? this.title,
      url: url ?? this.url,
      storagePath: storagePath,
      note: note ?? this.note,
      isDone: isDone ?? this.isDone,
      createdBy: createdBy,
      createdAt: createdAt,
      isHiddenUntilDay: isHiddenUntilDay ?? this.isHiddenUntilDay,
      revealedEarlyAt: revealedEarlyAt ?? this.revealedEarlyAt,
      isLockedSurprise: isLockedSurprise ?? this.isLockedSurprise,
      unlockDate: unlockDate ?? this.unlockDate,
      creatorNickname: creatorNickname ?? this.creatorNickname,
    );
  }
}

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
