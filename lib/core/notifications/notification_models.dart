import 'package:flutter/foundation.dart';

enum CoupleNotificationType {
  boop(dbValue: 'boop', emoji: '🍑', label: 'Boop'),
  mood(dbValue: 'mood', emoji: '💭', label: 'Mood'),
  loveNote(dbValue: 'love_note', emoji: '💌', label: 'Love Note'),
  match(dbValue: 'match', emoji: '✨', label: 'Match'),
  dailyAnswer(dbValue: 'daily_answer', emoji: '💬', label: 'Daily Question'),
  unlinkRequest(
    dbValue: 'unlink_request',
    emoji: '🕊️',
    label: 'Gentle Check-In',
  ),
  unlinkCancelled(
    dbValue: 'unlink_cancelled',
    emoji: '🌿',
    label: 'Space Kept Open',
  ),
  unlinkCompleted(
    dbValue: 'unlink_completed',
    emoji: '🤍',
    label: 'Chapter Closed',
  ),
  system(dbValue: 'system', emoji: '🍓', label: 'Dearly');

  const CoupleNotificationType({
    required this.dbValue,
    required this.emoji,
    required this.label,
  });

  final String dbValue;
  final String emoji;
  final String label;

  static CoupleNotificationType fromDbValue(String? value) {
    for (final t in CoupleNotificationType.values) {
      if (t.dbValue == value) return t;
    }
    return CoupleNotificationType.system;
  }
}

@immutable
class CoupleNotification {
  const CoupleNotification({
    required this.id,
    required this.coupleId,
    required this.recipientId,
    this.senderId,
    required this.type,
    required this.title,
    required this.body,
    this.isRead = false,
    required this.createdAt,
  });

  final String id;
  final String coupleId;
  final String recipientId;
  final String? senderId;
  final CoupleNotificationType type;
  final String title;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  factory CoupleNotification.fromJson(Map<String, dynamic> json) {
    return CoupleNotification(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      recipientId: json['recipient_id'] as String,
      senderId: json['sender_id'] as String?,
      type: CoupleNotificationType.fromDbValue(json['type'] as String?),
      title: (json['title'] as String? ?? '').trim(),
      body: (json['body'] as String? ?? '').trim(),
      isRead: (json['is_read'] as bool?) ?? false,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }

  CoupleNotification copyWith({bool? isRead}) {
    return CoupleNotification(
      id: id,
      coupleId: coupleId,
      recipientId: recipientId,
      senderId: senderId,
      type: type,
      title: title,
      body: body,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

@immutable
class BoopSendResult {
  const BoopSendResult({
    required this.sent,
    required this.retryAfterSeconds,
    this.notification,
  });

  final bool sent;
  final int retryAfterSeconds;
  final CoupleNotification? notification;

  factory BoopSendResult.fromRpc(Object? raw) {
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      final sent = (map['sent'] as bool?) ?? false;
      final retry = (map['retry_after_seconds'] as num?)?.toInt() ?? 0;
      final notifRaw = map['notification'];
      CoupleNotification? notification;
      if (notifRaw is Map) {
        notification = CoupleNotification.fromJson(
          Map<String, dynamic>.from(notifRaw),
        );
      } else if (map.containsKey('id') && map.containsKey('recipient_id')) {
        // Legacy direct-row fallback
        notification = CoupleNotification.fromJson(map);
        return BoopSendResult(
          sent: true,
          retryAfterSeconds: BoopCooldownMath.cooldownSeconds,
          notification: notification,
        );
      }
      return BoopSendResult(
        sent: sent,
        retryAfterSeconds: retry.clamp(0, BoopCooldownMath.cooldownSeconds),
        notification: notification,
      );
    }
    return const BoopSendResult(sent: false, retryAfterSeconds: 0);
  }
}

abstract final class BoopCooldownMath {
  static const int cooldownSeconds = 300; // 5 minutes
  static const Duration cooldownDuration = Duration(seconds: cooldownSeconds);

  /// Returns whole remaining seconds until [cooldownUntil], or `0` if expired.
  static int remainingSeconds(DateTime? cooldownUntil, {DateTime? now}) {
    if (cooldownUntil == null) return 0;
    final reference = (now ?? DateTime.now()).toUtc();
    final diffMs = cooldownUntil.toUtc().difference(reference).inMilliseconds;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  /// Friendly compact cooldown label for the Home Boop pill.
  ///
  /// Examples:
  /// - 245s -> `5m left`
  /// - 181s -> `4m left`
  /// - 60s -> `1m left`
  /// - 42s -> `42s left`
  static String formatRemaining(int seconds) {
    if (seconds <= 0) return '';
    if (seconds >= 60) {
      final mins = (seconds / 60).ceil();
      return '${mins}m left';
    }
    return '${seconds}s left';
  }
}
