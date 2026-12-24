import 'package:material_ui/material_ui.dart';

@immutable
class CoupleMessage {
  const CoupleMessage({
    required this.id,
    required this.coupleId,
    required this.senderId,
    required this.body,
    this.photoPath,
    this.replyToId,
    this.sharedPostId,
    this.quotedNoteText,
    this.reactionEmoji,
    this.readAt,
    required this.createdAt,
  });

  static const int maxBodyLength = 1000;
  static const int maxQuotedNoteLength = 200;
  static const List<String> quickReactions = ['❤️', '🥺', '😂', '✨', '🔥'];

  final String id;
  final String coupleId;
  final String senderId;
  final String body;
  final String? photoPath;
  final String? replyToId;
  final String? sharedPostId;
  final String? quotedNoteText;
  final String? reactionEmoji;
  final DateTime? readAt;
  final DateTime createdAt;

  bool get hasPhoto => photoPath != null && photoPath!.trim().isNotEmpty;
  bool get hasBody => body.trim().isNotEmpty;
  bool get hasSharedPost =>
      sharedPostId != null && sharedPostId!.trim().isNotEmpty;
  bool get hasQuotedNote =>
      quotedNoteText != null && quotedNoteText!.trim().isNotEmpty;
  bool get isRead => readAt != null;
  bool isSentBy(String? userId) => userId != null && senderId == userId;

  factory CoupleMessage.fromJson(Map<String, dynamic> json) {
    final readRaw = json['read_at'] as String?;
    final quotedRaw = json['quoted_note_text'] as String?;
    return CoupleMessage(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      senderId: json['sender_id'] as String,
      body: (json['body'] as String?) ?? '',
      photoPath: json['photo_path'] as String?,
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

/// Pure validation, reply resolution, and unread badge math for Private Chat.
abstract final class ChatMessageLogic {
  static bool isValidDraft({
    required String body,
    String? photoPath,
    String? sharedPostId,
  }) {
    if (body.length > CoupleMessage.maxBodyLength) return false;
    final hasText = body.trim().isNotEmpty;
    final hasImage = photoPath != null && photoPath.trim().isNotEmpty;
    final hasPost = sharedPostId != null && sharedPostId.trim().isNotEmpty;
    return hasText || hasImage || hasPost;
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
      if (target.hasSharedPost) return '🌸 Shared Community post';
      return target.hasPhoto ? '📷 Photo' : 'Message';
    }
    final prefix = target.hasPhoto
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
