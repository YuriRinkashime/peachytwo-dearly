import 'package:flutter/foundation.dart';

enum UnlinkReason {
  separateWays(
    dbValue: 'separate_ways',
    label: 'Going our separate ways',
    subtitle: 'Closing this chapter kindly and moving forward.',
    emoji: '🕊️',
  ),
  needSpace(
    dbValue: 'need_space',
    label: 'Taking a break / need space',
    subtitle: 'Stepping back for a while to rest and reflect.',
    emoji: '🌿',
  ),
  switchingAccounts(
    dbValue: 'switching_accounts',
    label: 'Switching accounts or starting fresh',
    subtitle: 'Re-pairing with a different login or a fresh space.',
    emoji: '✨',
  ),
  preferNotToSay(
    dbValue: 'prefer_not_to_say',
    label: 'Prefer not to say',
    subtitle: 'No explanation needed — we’ll keep things gentle.',
    emoji: '🤍',
  );

  const UnlinkReason({
    required this.dbValue,
    required this.label,
    required this.subtitle,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String subtitle;
  final String emoji;

  static UnlinkReason fromDbValue(String? value) {
    for (final reason in UnlinkReason.values) {
      if (reason.dbValue == value) return reason;
    }
    return UnlinkReason.preferNotToSay;
  }
}

enum UnlinkRequestStatus {
  pending('pending'),
  confirmed('confirmed'),
  cancelled('cancelled');

  const UnlinkRequestStatus(this.dbValue);
  final String dbValue;

  static UnlinkRequestStatus fromDbValue(String? value) {
    for (final status in UnlinkRequestStatus.values) {
      if (status.dbValue == value) return status;
    }
    return UnlinkRequestStatus.pending;
  }
}

@immutable
class UnlinkRequest {
  const UnlinkRequest({
    required this.id,
    required this.coupleId,
    required this.requestedBy,
    required this.reason,
    this.closingMessage,
    this.status = UnlinkRequestStatus.pending,
    this.partnerRespondedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  static const Duration soloSafetyWindow = Duration(days: 7);

  final String id;
  final String coupleId;
  final String requestedBy;
  final UnlinkReason reason;
  final String? closingMessage;
  final UnlinkRequestStatus status;
  final DateTime? partnerRespondedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPending => status == UnlinkRequestStatus.pending;

  bool isRequestedBy(String? userId) =>
      userId != null && userId == requestedBy;

  DateTime get soloUnlockAt => createdAt.toUtc().add(soloSafetyWindow);

  /// Partner can confirm immediately; requester can solo-confirm only after 7
  /// full days as a gentle safety net.
  bool canConfirmBy(String? userId, {DateTime? now}) {
    if (!isPending || userId == null || userId.isEmpty) return false;
    if (userId != requestedBy) return true;
    final nowUtc = (now ?? DateTime.now()).toUtc();
    return !nowUtc.isBefore(soloUnlockAt);
  }

  /// Whether the 7-day solo safety window has elapsed.
  bool isSoloSafetyUnlocked({DateTime? now}) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    return !nowUtc.isBefore(soloUnlockAt);
  }

  Duration remainingUntilSoloUnlock({DateTime? now}) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    if (!nowUtc.isBefore(soloUnlockAt)) return Duration.zero;
    return soloUnlockAt.difference(nowUtc);
  }

  int daysRemainingForSolo({DateTime? now}) {
    final remaining = remainingUntilSoloUnlock(now: now);
    if (remaining <= Duration.zero) return 0;
    return (remaining.inSeconds / Duration.secondsPerDay).ceil();
  }

  factory UnlinkRequest.fromJson(Map<String, dynamic> json) {
    final rawMessage = (json['closing_message'] as String?)?.trim();
    return UnlinkRequest(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      requestedBy: json['requested_by'] as String,
      reason: UnlinkReason.fromDbValue(json['reason_code'] as String?),
      closingMessage: (rawMessage == null || rawMessage.isEmpty)
          ? null
          : rawMessage,
      status: UnlinkRequestStatus.fromDbValue(json['status'] as String?),
      partnerRespondedAt: _parseUtc(json['partner_responded_at']),
      createdAt: _parseUtc(json['created_at']) ?? DateTime.now().toUtc(),
      updatedAt: _parseUtc(json['updated_at']) ?? DateTime.now().toUtc(),
    );
  }
}

DateTime? _parseUtc(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value)?.toUtc();
}
