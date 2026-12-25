import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/notifications/sweet_nudge_scheduler.dart';

// =============================================================================
// 1. Bucket List Models & Pure Logic
// =============================================================================

enum BucketCategory {
  travel(dbValue: 'travel', label: 'Travel', emoji: '✈️'),
  dates(dbValue: 'dates', label: 'Dates', emoji: '🕯️'),
  movies(dbValue: 'movies', label: 'Movies', emoji: '🎬'),
  food(dbValue: 'food', label: 'Food', emoji: '🍜'),
  milestones(dbValue: 'milestones', label: 'Milestones', emoji: '💍');

  const BucketCategory({
    required this.dbValue,
    required this.label,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String emoji;

  static BucketCategory fromDbValue(String? value) {
    for (final c in BucketCategory.values) {
      if (c.dbValue == value) return c;
    }
    return BucketCategory.dates;
  }
}

@immutable
class BucketItem {
  const BucketItem({
    required this.id,
    required this.coupleId,
    required this.title,
    required this.category,
    this.notes = '',
    this.isCompleted = false,
    this.completedAt,
    this.proofPhotoPath,
    required this.createdBy,
    required this.createdAt,
  });

  static const int maxTitleLength = 120;
  static const int maxNotesLength = 300;

  final String id;
  final String coupleId;
  final String title;
  final BucketCategory category;
  final String notes;
  final bool isCompleted;
  final DateTime? completedAt;
  final String? proofPhotoPath;
  final String createdBy;
  final DateTime createdAt;

  bool get hasNotes => notes.trim().isNotEmpty;
  bool get hasProofPhoto =>
      proofPhotoPath != null && proofPhotoPath!.trim().isNotEmpty;

  factory BucketItem.fromJson(Map<String, dynamic> json) {
    return BucketItem(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      title: (json['title'] as String? ?? '').trim(),
      category: BucketCategory.fromDbValue(json['category'] as String?),
      notes: (json['notes'] as String? ?? '').trim(),
      isCompleted: (json['is_completed'] as bool?) ?? false,
      completedAt: DateTime.tryParse(
        json['completed_at'] as String? ?? '',
      )?.toUtc(),
      proofPhotoPath: (json['proof_photo_path'] as String?)?.trim(),
      createdBy: json['created_by'] as String,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }

  BucketItem copyWith({
    String? title,
    BucketCategory? category,
    String? notes,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? proofPhotoPath,
    bool clearProofPhoto = false,
  }) {
    return BucketItem(
      id: id,
      coupleId: coupleId,
      title: title ?? this.title,
      category: category ?? this.category,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      proofPhotoPath: clearProofPhoto
          ? null
          : (proofPhotoPath ?? this.proofPhotoPath),
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }
}

@immutable
class BucketProgressSummary {
  const BucketProgressSummary({
    required this.completed,
    required this.total,
    required this.fraction,
  });

  final int completed;
  final int total;
  final double fraction;

  String get label => '$completed of $total dreams done';
  int get percent => (fraction * 100).round();
}

abstract final class BucketListLogic {
  static bool isValidTitle(String raw) {
    final trimmed = raw.trim();
    return trimmed.isNotEmpty && trimmed.length <= BucketItem.maxTitleLength;
  }

  static List<BucketItem> filterAndSort(
    List<BucketItem> items, {
    BucketCategory? category,
  }) {
    final filtered = category == null
        ? List<BucketItem>.from(items)
        : items.where((i) => i.category == category).toList();

    filtered.sort((a, b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      if (a.isCompleted) {
        final aDone = a.completedAt ?? a.createdAt;
        final bDone = b.completedAt ?? b.createdAt;
        return bDone.compareTo(aDone);
      }
      return b.createdAt.compareTo(a.createdAt);
    });
    return filtered;
  }

  static BucketProgressSummary summarize(List<BucketItem> items) {
    final total = items.length;
    if (total == 0) {
      return const BucketProgressSummary(completed: 0, total: 0, fraction: 0);
    }
    final completed = items.where((i) => i.isCompleted).length;
    return BucketProgressSummary(
      completed: completed,
      total: total,
      fraction: (completed / total).clamp(0.0, 1.0),
    );
  }
}

// =============================================================================
// 2. Date Fund Savings Jars Models & Atomic Math
// =============================================================================

@immutable
class SavingsJar {
  const SavingsJar({
    required this.id,
    required this.coupleId,
    required this.title,
    this.emoji = '🫙',
    this.currency = '₱',
    required this.targetAmount,
    this.currentAmount = 0,
    this.targetDate,
    required this.createdBy,
    required this.createdAt,
  });

  static const int maxTitleLength = 80;
  static const List<String> emojiPresets = [
    '🫙',
    '✈️',
    '🍣',
    '🏖️',
    '🎟️',
    '💍',
    '🏠',
    '☕',
  ];
  static const List<String> currencyPresets = ['₱', '\$', '€', '£', '¥', '₩'];

  final String id;
  final String coupleId;
  final String title;
  final String emoji;
  final String currency;
  final double targetAmount;
  final double currentAmount;
  final DateTime? targetDate;
  final String createdBy;
  final DateTime createdAt;

  double get progressFraction =>
      targetAmount <= 0 ? 0.0 : (currentAmount / targetAmount).clamp(0.0, 1.0);

  int get progressPercent => (progressFraction * 100).round();

  bool get isGoalReached => targetAmount > 0 && currentAmount >= targetAmount;

  double get remainingAmount =>
      math.max(0.0, double.parse((targetAmount - currentAmount).toStringAsFixed(2)));

  factory SavingsJar.fromJson(Map<String, dynamic> json) {
    return SavingsJar(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      title: (json['title'] as String? ?? '').trim(),
      emoji: (json['emoji'] as String? ?? '🫙').trim(),
      currency: (json['currency'] as String? ?? '₱').trim(),
      targetAmount: _parseNumeric(json['target_amount']),
      currentAmount: math.max(0.0, _parseNumeric(json['current_amount'])),
      targetDate: _parseDateOnly(json['target_date'] as String?),
      createdBy: json['created_by'] as String,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }

  SavingsJar copyWith({
    String? title,
    String? emoji,
    String? currency,
    double? targetAmount,
    double? currentAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
  }) {
    return SavingsJar(
      id: id,
      coupleId: coupleId,
      title: title ?? this.title,
      emoji: emoji ?? this.emoji,
      currency: currency ?? this.currency,
      targetAmount: targetAmount ?? this.targetAmount,
      currentAmount: currentAmount ?? this.currentAmount,
      targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }
}

@immutable
class SavingsLog {
  const SavingsLog({
    required this.id,
    required this.jarId,
    required this.coupleId,
    required this.contributorId,
    required this.amount,
    this.note = '',
    required this.createdAt,
  });

  static const int maxNoteLength = 120;

  final String id;
  final String jarId;
  final String coupleId;
  final String contributorId;
  final double amount;
  final String note;
  final DateTime createdAt;

  bool get isDeposit => amount > 0;
  bool get hasNote => note.trim().isNotEmpty;

  factory SavingsLog.fromJson(Map<String, dynamic> json) {
    return SavingsLog(
      id: json['id'] as String,
      jarId: json['jar_id'] as String,
      coupleId: json['couple_id'] as String,
      contributorId: json['contributor_id'] as String,
      amount: _parseNumeric(json['amount']),
      note: (json['note'] as String? ?? '').trim(),
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

@immutable
class SavingsContributionResult {
  const SavingsContributionResult({
    required this.jar,
    required this.log,
    this.milestoneHit = false,
    this.treatsAwarded = 0,
  });

  final SavingsJar jar;
  final SavingsLog log;
  final bool milestoneHit;
  final int treatsAwarded;

  factory SavingsContributionResult.fromRpc(Map<String, dynamic> raw) {
    final jarMap = Map<String, dynamic>.from(raw['jar'] as Map);
    final logMap = Map<String, dynamic>.from(raw['log'] as Map);
    return SavingsContributionResult(
      jar: SavingsJar.fromJson(jarMap),
      log: SavingsLog.fromJson(logMap),
      milestoneHit: (raw['milestone_hit'] as bool?) ?? false,
      treatsAwarded: (raw['treats_awarded'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class SavingsContributorBreakdown {
  const SavingsContributorBreakdown({
    required this.myTotal,
    required this.partnerTotal,
  });

  final double myTotal;
  final double partnerTotal;

  double get combined => myTotal + partnerTotal;
  double get myShare => combined <= 0 ? 0.5 : (myTotal / combined).clamp(0.0, 1.0);
}

abstract final class SavingsJarMath {
  /// Mirrors server-side atomic balance math: rounds to 2 decimals and floors at 0.
  static double applyContribution({
    required double currentAmount,
    required double delta,
  }) {
    final roundedDelta = double.parse(delta.toStringAsFixed(2));
    final next = double.parse((currentAmount + roundedDelta).toStringAsFixed(2));
    return next < 0 ? 0.0 : next;
  }

  /// Returns `true` if a positive deposit crosses a 25% / 50% / 75% / 100% milestone.
  static bool crossedMilestone({
    required double previousAmount,
    required double nextAmount,
    required double targetAmount,
  }) {
    if (targetAmount <= 0 || nextAmount <= previousAmount) return false;
    final oldTier = math.min(4, ((previousAmount / targetAmount) * 4).floor());
    final newTier = math.min(4, ((nextAmount / targetAmount) * 4).floor());
    return newTier > oldTier;
  }

  /// Computes net contribution per partner for a given jar's logs (floored at 0 per person).
  static SavingsContributorBreakdown breakdownForJar({
    required List<SavingsLog> logs,
    required String jarId,
    required String? myUserId,
  }) {
    var mine = 0.0;
    var partner = 0.0;
    for (final log in logs) {
      if (log.jarId != jarId) continue;
      if (myUserId != null && log.contributorId == myUserId) {
        mine += log.amount;
      } else {
        partner += log.amount;
      }
    }
    return SavingsContributorBreakdown(
      myTotal: math.max(0.0, double.parse(mine.toStringAsFixed(2))),
      partnerTotal: math.max(0.0, double.parse(partner.toStringAsFixed(2))),
    );
  }

  static String formatMoney(double amount, {String currency = '₱'}) {
    final isNeg = amount < 0;
    final absVal = amount.abs();
    final hasDecimals = (absVal - absVal.truncateToDouble()).abs() > 0.004;
    final fixed = absVal.toStringAsFixed(hasDecimals ? 2 : 0);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      final fromRight = intPart.length - i;
      if (i > 0 && fromRight % 3 == 0) {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    final formatted = hasDecimals ? '$buf.${parts[1]}' : buf.toString();
    return '${isNeg ? '-' : ''}$currency$formatted';
  }
}

// =============================================================================
// 3. Open-When Time Capsules Models & Lock/Unlock Masking
// =============================================================================

@immutable
class TimeCapsule {
  const TimeCapsule({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.title,
    this.occasionLabel = 'Future Date',
    this.messageBody,
    this.photoPath,
    required this.unlockAt,
    this.openedAt,
    required this.createdAt,
    this.isUnlockedFromServer,
    this.hasPhoto = false,
  });

  static const int maxTitleLength = 100;
  static const int maxOccasionLength = 80;
  static const int maxBodyLength = 1500;

  final String id;
  final String coupleId;
  final String authorId;
  final String title;
  final String occasionLabel;
  final String? messageBody;
  final String? photoPath;
  final DateTime unlockAt;
  final DateTime? openedAt;
  final DateTime createdAt;
  final bool? isUnlockedFromServer;
  final bool hasPhoto;

  bool isAuthoredBy(String? userId) => userId != null && authorId == userId;

  bool isUnlockedAt({DateTime? now}) {
    final reference = (now ?? DateTime.now()).toUtc();
    return !reference.isBefore(unlockAt.toUtc());
  }

  bool isLockedAt({DateTime? now}) => !isUnlockedAt(now: now);

  bool get isOpened => openedAt != null;

  bool isReadyToUnsealAt({DateTime? now}) =>
      isUnlockedAt(now: now) && openedAt == null;

  bool get isContentMasked => messageBody == null;

  /// Compact 1-line summary shown to the author while their own capsule is still sealed.
  String? get authorLockedSummary {
    final body = messageBody?.trim();
    if (body == null || body.isEmpty) return null;
    if (body.length <= 90) return body;
    return '${body.substring(0, 90).trimRight()}…';
  }

  factory TimeCapsule.fromJson(Map<String, dynamic> json) {
    final photo = (json['photo_path'] as String?)?.trim();
    return TimeCapsule(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      authorId: json['author_id'] as String,
      title: (json['title'] as String? ?? '').trim(),
      occasionLabel: (json['occasion_label'] as String? ?? 'Future Date').trim(),
      messageBody: json['message_body'] as String?,
      photoPath: (photo != null && photo.isNotEmpty) ? photo : null,
      unlockAt:
          DateTime.tryParse(json['unlock_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      openedAt: DateTime.tryParse(
        json['opened_at'] as String? ?? '',
      )?.toUtc(),
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      isUnlockedFromServer: json['is_unlocked'] as bool?,
      hasPhoto: (json['has_photo'] as bool?) ??
          (photo != null && photo.isNotEmpty),
    );
  }

  TimeCapsule copyWith({
    String? messageBody,
    bool clearMessageBody = false,
    String? photoPath,
    bool clearPhotoPath = false,
    DateTime? openedAt,
    bool? isUnlockedFromServer,
    bool? hasPhoto,
  }) {
    return TimeCapsule(
      id: id,
      coupleId: coupleId,
      authorId: authorId,
      title: title,
      occasionLabel: occasionLabel,
      messageBody: clearMessageBody ? null : (messageBody ?? this.messageBody),
      photoPath: clearPhotoPath ? null : (photoPath ?? this.photoPath),
      unlockAt: unlockAt,
      openedAt: openedAt ?? this.openedAt,
      createdAt: createdAt,
      isUnlockedFromServer: isUnlockedFromServer ?? this.isUnlockedFromServer,
      hasPhoto: hasPhoto ?? this.hasPhoto,
    );
  }
}

@immutable
class PlannedCapsuleReminder {
  const PlannedCapsuleReminder({
    required this.id,
    required this.capsuleId,
    required this.scheduledAt,
    required this.title,
    required this.body,
  });

  final int id;
  final String capsuleId;
  final DateTime scheduledAt;
  final String title;
  final String body;
}

abstract final class TimeCapsuleLogic {
  static const int baseNotificationId = 70000;
  static const int maxCapsuleReminders = 30;

  static const List<String> occasionPresets = [
    'Open on our Monthsary',
    'Open on our Anniversary',
    'Open when you miss me',
    'Open on your Birthday',
    'Open on New Year’s Eve',
    'Future Date',
  ];

  /// Mirrors the server-side `get_couple_time_capsules()` masking invariant:
  /// - When `now < unlockAt` and viewer is NOT the author: masks `messageBody` & `photoPath`.
  /// - Author retains their own locked note summary while sealed.
  /// - Once `now >= unlockAt`, full content is visible to both partners.
  static TimeCapsule maskForViewer(
    TimeCapsule capsule, {
    required String? viewerUserId,
    DateTime? now,
  }) {
    final unlocked = capsule.isUnlockedAt(now: now);
    final isAuthor = capsule.isAuthoredBy(viewerUserId);
    if (unlocked || isAuthor) {
      return capsule.copyWith(isUnlockedFromServer: unlocked);
    }
    return capsule.copyWith(
      clearMessageBody: true,
      clearPhotoPath: true,
      isUnlockedFromServer: false,
      hasPhoto: capsule.hasPhoto ||
          (capsule.photoPath != null && capsule.photoPath!.isNotEmpty),
    );
  }

  /// Friendly live countdown label for sealed envelopes.
  static String formatCountdown(DateTime unlockAt, {DateTime? now}) {
    final reference = (now ?? DateTime.now()).toUtc();
    final diff = unlockAt.toUtc().difference(reference);
    if (diff <= Duration.zero) {
      return 'Ready to unseal ✨';
    }
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final mins = diff.inMinutes % 60;
    if (days >= 1) {
      return hours > 0 ? 'Unlocks in ${days}d ${hours}h' : 'Unlocks in ${days}d';
    }
    if (hours >= 1) {
      return mins > 0 ? 'Unlocks in ${hours}h ${mins}m' : 'Unlocks in ${hours}h';
    }
    if (mins >= 1) {
      return 'Unlocks in ${mins}m';
    }
    return 'Unlocks in < 1m';
  }

  /// Plans local unlock-day reminders for future sealed capsules, respecting quiet hours.
  static List<PlannedCapsuleReminder> planUnlockReminders({
    required List<TimeCapsule> capsules,
    required int quietStartHour,
    required int quietEndHour,
    DateTime? now,
  }) {
    final referenceLocal = (now ?? DateTime.now()).toLocal();
    final upcoming = capsules
        .where(
          (c) =>
              c.openedAt == null &&
              c.unlockAt.toLocal().isAfter(referenceLocal),
        )
        .toList()
      ..sort((a, b) => a.unlockAt.compareTo(b.unlockAt));

    final plans = <PlannedCapsuleReminder>[];
    for (var i = 0; i < upcoming.length && i < maxCapsuleReminders; i++) {
      final capsule = upcoming[i];
      var fireAt = capsule.unlockAt.toLocal();
      if (SweetNudgeScheduler.isHourInQuietWindow(
        fireAt.hour,
        quietStartHour: quietStartHour,
        quietEndHour: quietEndHour,
      )) {
        // Shift to quietEndHour:05 of the same or next morning.
        var candidate = DateTime(
          fireAt.year,
          fireAt.month,
          fireAt.day,
          quietEndHour,
          5,
        );
        if (!candidate.isAfter(fireAt)) {
          candidate = candidate.add(const Duration(days: 1));
        }
        fireAt = candidate;
      }
      if (!fireAt.isAfter(referenceLocal)) continue;
      plans.add(
        PlannedCapsuleReminder(
          id: baseNotificationId + i,
          capsuleId: capsule.id,
          scheduledAt: fireAt,
          title: 'Time Capsule ready to open 💌',
          body: '“${capsule.title}” (${capsule.occasionLabel}) is ready to unseal!',
        ),
      );
    }
    return plans;
  }
}

double _parseNumeric(Object? raw) {
  if (raw == null) return 0.0;
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw) ?? 0.0;
  return 0.0;
}

DateTime? _parseDateOnly(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final parts = raw.trim().split('-');
  if (parts.length < 3) return DateTime.tryParse(raw);
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2].substring(0, math.min(2, parts[2].length)));
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}
