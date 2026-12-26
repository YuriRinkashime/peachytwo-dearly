import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';

@immutable
class CoupleMessage {
  const CoupleMessage({
    required this.id,
    required this.coupleId,
    required this.senderId,
    required this.body,
    this.photoPath,
    this.audioPath,
    this.audioDurationMs,
    this.replyToId,
    this.sharedPostId,
    this.quotedNoteText,
    this.reactionEmoji,
    this.readAt,
    required this.createdAt,
  });

  static const int maxBodyLength = 1000;
  static const int maxQuotedNoteLength = 200;
  static const int minVoiceDurationMs = 500;
  static const int maxVoiceDurationMs = 60000;
  static const int maxDbVoiceDurationMs = 65000;
  static const List<String> quickReactions = [
    '❤️',
    '🥰',
    '🥺',
    '😂',
    '🍑',
    '✨',
    '🔥',
  ];

  final String id;
  final String coupleId;
  final String senderId;
  final String body;
  final String? photoPath;
  final String? audioPath;
  final int? audioDurationMs;
  final String? replyToId;
  final String? sharedPostId;
  final String? quotedNoteText;
  final String? reactionEmoji;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get hasPhoto => photoPath != null && photoPath!.trim().isNotEmpty;
  bool get hasVoiceNote => audioPath != null && audioPath!.trim().isNotEmpty;
  bool get hasBody => body.trim().isNotEmpty;
  bool get hasSharedPost =>
      sharedPostId != null && sharedPostId!.trim().isNotEmpty;
  bool get hasQuotedNote =>
      quotedNoteText != null && quotedNoteText!.trim().isNotEmpty;
  bool get isRead => readAt != null;
  bool isSentBy(String? userId) => userId != null && senderId == userId;

  Duration get voiceDuration => Duration(
    milliseconds: (audioDurationMs ?? 0).clamp(0, maxDbVoiceDurationMs),
  );

  String get formattedVoiceDuration =>
      ChatVoiceLogic.formatDurationMs(audioDurationMs);

  factory CoupleMessage.fromJson(Map<String, dynamic> json) {
    final readRaw = json['read_at'] as String?;
    final quotedRaw = json['quoted_note_text'] as String?;
    final audioRaw = json['audio_path'] as String?;
    return CoupleMessage(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      senderId: json['sender_id'] as String,
      body: (json['body'] as String?) ?? '',
      photoPath: json['photo_path'] as String?,
      audioPath: audioRaw?.trim().isEmpty == true ? null : audioRaw?.trim(),
      audioDurationMs: (json['audio_duration_ms'] as num?)?.toInt(),
      replyToId: json['reply_to_id'] as String?,
      sharedPostId: json['shared_post_id'] as String?,
      quotedNoteText:
          quotedRaw?.trim().isEmpty == true ? null : quotedRaw?.trim(),
      reactionEmoji: json['reaction_emoji'] as String?,
      readAt: readRaw != null ? DateTime.tryParse(readRaw)?.toUtc() : null,
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }

  CoupleMessage copyWith({
    String? reactionEmoji,
    bool clearReaction = false,
    DateTime? readAt,
  }) {
    return CoupleMessage(
      id: id,
      coupleId: coupleId,
      senderId: senderId,
      body: body,
      photoPath: photoPath,
      audioPath: audioPath,
      audioDurationMs: audioDurationMs,
      replyToId: replyToId,
      sharedPostId: sharedPostId,
      quotedNoteText: quotedNoteText,
      reactionEmoji: clearReaction
          ? null
          : (reactionEmoji ?? this.reactionEmoji),
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }
}

/// Pure formatting, duration bounds, and platform-runtime guard logic for
/// Private Chat Voice Notes.
abstract final class ChatVoiceLogic {
  static const int encodeBitRate = 64000;
  static const int encodeSampleRate = 22050;
  static const int maxRecordingSeconds = 60;

  /// Formats a [Duration] as `M:SS` (e.g. `0:18`, `1:00`).
  static String formatDuration(Duration duration) {
    final safeSeconds = duration.isNegative ? 0 : duration.inSeconds;
    final mins = safeSeconds ~/ 60;
    final secs = safeSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  /// Formats millisecond voice note duration cleanly (`500..65000` -> `0:01..1:05`).
  static String formatDurationMs(int? durationMs) {
    if (durationMs == null || durationMs <= 0) return '0:00';
    final totalSeconds = durationMs < CoupleMessage.minVoiceDurationMs
        ? 0
        : (durationMs / 1000).round().clamp(1, 65);
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  static bool isValidDurationMs(int durationMs) =>
      durationMs >= CoupleMessage.minVoiceDurationMs &&
      durationMs <= CoupleMessage.maxDbVoiceDurationMs;

  static int clampDurationMs(int rawMs) => rawMs.clamp(
    CoupleMessage.minVoiceDurationMs,
    CoupleMessage.maxDbVoiceDurationMs,
  );

  /// Returns `true` only on a real Android device runtime (never on web,
  /// desktop, or inside `flutter test` where native audio plugins aren't bound).
  static bool isAudioRuntimeSupported({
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

/// Pure validation, reply resolution, and unread badge math for Private Chat.
abstract final class ChatMessageLogic {
  static bool isValidDraft({
    required String body,
    String? photoPath,
    String? audioPath,
    String? sharedPostId,
  }) {
    if (body.length > CoupleMessage.maxBodyLength) return false;
    final hasText = body.trim().isNotEmpty;
    final hasImage = photoPath != null && photoPath.trim().isNotEmpty;
    final hasAudio = audioPath != null && audioPath.trim().isNotEmpty;
    final hasPost = sharedPostId != null && sharedPostId.trim().isNotEmpty;
    return hasText || hasImage || hasAudio || hasPost;
  }

  static CoupleMessage? resolveReplyTarget(
    CoupleMessage message,
    Map<String, CoupleMessage> messagesById,
  ) {
    final targetId = message.replyToId;
    if (targetId == null || targetId.isEmpty) return null;
    return messagesById[targetId];
  }

  static String replyPreviewText(CoupleMessage target, {int maxChars = 72}) {
    final clean = target.body.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) {
      if (target.hasVoiceNote) {
        return '🎙️ Voice note (${target.formattedVoiceDuration})';
      }
      if (target.hasSharedPost) return '🌸 Shared Community post';
      return target.hasPhoto ? '📷 Photo' : 'Message';
    }
    final prefix = target.hasVoiceNote
        ? '🎙️ '
        : target.hasPhoto
        ? '📷 '
        : target.hasSharedPost
        ? '🌸 '
        : '';
    final combined = '$prefix$clean';
    if (combined.length <= maxChars) return combined;
    return '${combined.substring(0, maxChars - 1)}…';
  }

  static int unreadCountForPartner(
    List<CoupleMessage> messages,
    String? myUserId,
  ) {
    if (myUserId == null) return 0;
    var count = 0;
    for (final m in messages) {
      if (m.senderId != myUserId && m.readAt == null) {
        count++;
      }
    }
    return count;
  }
}
