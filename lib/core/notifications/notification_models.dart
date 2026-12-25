import 'dart:convert';

import 'package:flutter/foundation.dart';

enum CoupleNotificationType {
  boop(dbValue: 'boop', emoji: '🍑', label: 'Boop'),
  chat(dbValue: 'chat', emoji: '💌', label: 'Chat'),
  comment(dbValue: 'comment', emoji: '💬', label: 'Comment'),
  mood(dbValue: 'mood', emoji: '💭', label: 'Mood'),
  petCare(dbValue: 'pet_care', emoji: '🐾', label: 'Couple Pet'),
  doodle(dbValue: 'doodle', emoji: '🎨', label: 'Doodle'),
  capsule(dbValue: 'capsule', emoji: '⏳', label: 'Time Capsule'),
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
    this.payload = const {},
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
  final Map<String, dynamic> payload;
  final bool isRead;
  final DateTime createdAt;

  factory CoupleNotification.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    final parsedPayload = rawPayload is Map
        ? Map<String, dynamic>.from(rawPayload)
        : const <String, dynamic>{};
    return CoupleNotification(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      recipientId: json['recipient_id'] as String,
      senderId: json['sender_id'] as String?,
      type: CoupleNotificationType.fromDbValue(json['type'] as String?),
      title: (json['title'] as String? ?? '').trim(),
      body: (json['body'] as String? ?? '').trim(),
      payload: parsedPayload,
      isRead: (json['is_read'] as bool?) ?? false,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }

  CoupleNotification copyWith({bool? isRead, Map<String, dynamic>? payload}) {
    return CoupleNotification(
      id: id,
      coupleId: coupleId,
      recipientId: recipientId,
      senderId: senderId,
      type: type,
      title: title,
      body: body,
      payload: payload ?? this.payload,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}

/// Structured navigation target decoded from a notification payload or row.
@immutable
class NotificationRouteTarget {
  const NotificationRouteTarget({
    required this.route,
    this.senderName,
    this.message,
    this.sentAt,
    this.postId,
    this.commentId,
    this.messageId,
    this.tab,
    this.openPartnerNote = false,
  });

  final String route;
  final String? senderName;
  final String? message;
  final String? sentAt;
  final String? postId;
  final String? commentId;
  final String? messageId;
  final String? tab;
  final bool openPartnerNote;

  /// Whether this route lives inside the main shell tab bar (use `go`) vs
  /// pushed on top of the root navigator (use `push`).
  bool get isShellTabRoute =>
      route == '/home' ||
      route == '/decide' ||
      route == '/play' ||
      route == '/memories' ||
      route == '/goals';

  /// Builds a valid `go_router` location string including query parameters.
  String toLocation() {
    final params = <String, String>{};
    if (route == '/home' && openPartnerNote) {
      params['openPartnerNote'] = '1';
    } else if (route == '/boop') {
      if (senderName != null && senderName!.trim().isNotEmpty) {
        params['sender'] = senderName!.trim();
      }
      if (message != null && message!.trim().isNotEmpty) {
        params['message'] = message!.trim();
      }
      if (sentAt != null && sentAt!.trim().isNotEmpty) {
        params['sentAt'] = sentAt!.trim();
      }
    } else if (route == '/memories' || route == '/community') {
      if (postId != null && postId!.trim().isNotEmpty) {
        params['postId'] = postId!.trim();
      }
      if (commentId != null && commentId!.trim().isNotEmpty) {
        params['commentId'] = commentId!.trim();
      }
    } else if (route == '/goals' && tab != null && tab!.trim().isNotEmpty) {
      params['tab'] = tab!.trim();
    }
    return Uri(
      path: route,
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }
}

/// Shared serializer & parser for Android local notification payloads and
/// in-app Notification Inbox deep-links.
abstract final class NotificationDeepLink {
  static String serializePayload(CoupleNotification notification) {
    final target = fromNotification(notification);
    final map = <String, dynamic>{
      'type': notification.type.dbValue,
      'route': target?.route ?? '/home',
      ...notification.payload,
    };
    if (notification.type == CoupleNotificationType.boop) {
      map.putIfAbsent(
        'sender_name',
        () => _extractSenderFromTitle(notification.title),
      );
      map.putIfAbsent('message', () => notification.body);
      map.putIfAbsent('sent_at', () => notification.createdAt.toIso8601String());
    }
    return jsonEncode(map);
  }

  static NotificationRouteTarget? fromNotification(
    CoupleNotification notification,
  ) {
    final payload = notification.payload;
    final rawRoute = (payload['route'] as String?)?.trim();
    final route = switch (notification.type) {
      CoupleNotificationType.boop => '/boop',
      CoupleNotificationType.chat => '/chat',
      CoupleNotificationType.comment =>
        (rawRoute == '/community' || payload['visibility'] == 'public')
            ? '/community'
            : '/memories',
      CoupleNotificationType.mood => '/home',
      CoupleNotificationType.petCare => '/pet',
      CoupleNotificationType.doodle =>
        (rawRoute == '/chat' || payload['sent_to_chat'] == true)
            ? '/chat'
            : '/home',
      CoupleNotificationType.capsule => '/goals',
      CoupleNotificationType.unlinkRequest => '/settings/unlink',
      CoupleNotificationType.match => '/decide',
      CoupleNotificationType.dailyAnswer => '/play',
      _ => (rawRoute != null && rawRoute.startsWith('/')) ? rawRoute : null,
    };
    if (route == null) return null;

    final openPartnerNote =
        payload['open_partner_note'] == true ||
        (notification.type == CoupleNotificationType.mood &&
            payload['open_partner_note'] != false);

    return NotificationRouteTarget(
      route: route,
      senderName:
          (payload['sender_name'] as String?) ??
          (notification.type == CoupleNotificationType.boop
              ? _extractSenderFromTitle(notification.title)
              : null),
      message: (payload['message'] as String?) ?? notification.body,
      sentAt:
          (payload['sent_at'] as String?) ??
          notification.createdAt.toIso8601String(),
      postId: payload['post_id'] as String?,
      commentId: payload['comment_id'] as String?,
      messageId: payload['message_id'] as String?,
      tab: (payload['tab'] as String?) ??
          (notification.type == CoupleNotificationType.capsule
              ? 'capsules'
              : null),
      openPartnerNote: openPartnerNote,
    );
  }

  static NotificationRouteTarget? parsePayload(String? rawPayload) {
    if (rawPayload == null || rawPayload.trim().isEmpty) return null;
    final trimmed = rawPayload.trim();

    // JSON payload (v0.9.0+)
    if (trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          final type = CoupleNotificationType.fromDbValue(
            map['type'] as String?,
          );
          var route = (map['route'] as String?)?.trim();
          if (route == null || !route.startsWith('/')) {
            route = switch (type) {
              CoupleNotificationType.boop => '/boop',
              CoupleNotificationType.chat => '/chat',
              CoupleNotificationType.comment =>
                map['visibility'] == 'public' ? '/community' : '/memories',
              CoupleNotificationType.mood => '/home',
              CoupleNotificationType.petCare => '/pet',
              CoupleNotificationType.doodle =>
                map['sent_to_chat'] == true ? '/chat' : '/home',
              CoupleNotificationType.capsule => '/goals',
              CoupleNotificationType.unlinkRequest => '/settings/unlink',
              CoupleNotificationType.match => '/decide',
              CoupleNotificationType.dailyAnswer => '/play',
              _ => '/home',
            };
          }
          final openPartnerNote =
              map['open_partner_note'] == true ||
              (type == CoupleNotificationType.mood &&
                  map['open_partner_note'] != false);
          return NotificationRouteTarget(
            route: route,
            senderName: map['sender_name'] as String?,
            message: map['message'] as String?,
            sentAt: map['sent_at'] as String?,
            postId: map['post_id'] as String?,
            commentId: map['comment_id'] as String?,
            messageId: map['message_id'] as String?,
            tab: (map['tab'] as String?) ??
                (type == CoupleNotificationType.capsule ? 'capsules' : null),
            openPartnerNote: openPartnerNote,
          );
        }
      } catch (_) {
        return null;
      }
    }

    // Legacy string payloads
    return switch (trimmed) {
      'boop' => const NotificationRouteTarget(route: '/boop'),
      'chat' => const NotificationRouteTarget(route: '/chat'),
      'mood' => const NotificationRouteTarget(
        route: '/home',
        openPartnerNote: true,
      ),
      'pet_care' => const NotificationRouteTarget(route: '/pet'),
      'doodle' => const NotificationRouteTarget(route: '/home'),
      'capsule' => const NotificationRouteTarget(
        route: '/goals',
        tab: 'capsules',
      ),
      'monthsary' => const NotificationRouteTarget(route: '/monthsary'),
      'unlink_request' => const NotificationRouteTarget(
        route: '/settings/unlink',
      ),
      'comment' => const NotificationRouteTarget(route: '/memories'),
      _ => null,
    };
  }

  static String _extractSenderFromTitle(String title) {
    final idx = title.toLowerCase().indexOf(' booped');
    if (idx > 0) {
      return title.substring(0, idx).trim();
    }
    return 'Your partner';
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
  static String formatRemaining(int seconds) {
    if (seconds <= 0) return '';
    if (seconds >= 60) {
      final mins = (seconds / 60).ceil();
      return '${mins}m left';
    }
    return '${seconds}s left';
  }
}
