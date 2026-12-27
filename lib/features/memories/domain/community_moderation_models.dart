import 'package:material_ui/material_ui.dart';

enum CommunityReportTargetType {
  post(dbValue: 'post', label: 'Post'),
  comment(dbValue: 'comment', label: 'Comment');

  const CommunityReportTargetType({
    required this.dbValue,
    required this.label,
  });

  final String dbValue;
  final String label;

  static CommunityReportTargetType fromDbValue(String? value) {
    if (value == 'comment') return CommunityReportTargetType.comment;
    return CommunityReportTargetType.post;
  }
}

enum CommunityReportReason {
  spam(
    dbValue: 'spam',
    label: 'Spam',
    emoji: '🚫',
    description: 'Unsolicited promotion, scam links, or repetitive junk',
  ),
  inappropriate(
    dbValue: 'inappropriate',
    label: 'Inappropriate',
    emoji: '⚠️',
    description: 'Explicit, unsafe, or off-topic content for Dearly',
  ),
  harassment(
    dbValue: 'harassment',
    label: 'Harassment',
    emoji: '🛡️',
    description: 'Bullying, hate speech, or unkind personal attacks',
  ),
  other(
    dbValue: 'other',
    label: 'Other',
    emoji: '📝',
    description: 'Something else that needs a moderator check',
  );

  const CommunityReportReason({
    required this.dbValue,
    required this.label,
    required this.emoji,
    required this.description,
  });

  final String dbValue;
  final String label;
  final String emoji;
  final String description;

  static CommunityReportReason fromDbValue(String? value) {
    for (final r in CommunityReportReason.values) {
      if (r.dbValue == value) return r;
    }
    return CommunityReportReason.other;
  }
}

enum CommunityReportStatus {
  open(dbValue: 'open', label: 'Open', emoji: '🚨'),
  reviewed(dbValue: 'reviewed', label: 'Reviewed', emoji: '👀'),
  removed(dbValue: 'removed', label: 'Removed', emoji: '🗑️'),
  dismissed(dbValue: 'dismissed', label: 'Dismissed', emoji: '✓');

  const CommunityReportStatus({
    required this.dbValue,
    required this.label,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String emoji;

  static CommunityReportStatus fromDbValue(String? value) {
    for (final s in CommunityReportStatus.values) {
      if (s.dbValue == value) return s;
    }
    return CommunityReportStatus.open;
  }
}

/// Pure validation helper for [ReportCommunitySheet].
abstract final class CommunityReportValidator {
  static const int maxDetailsLength = 500;

  static String? validateDetails(
    String? raw, {
    required CommunityReportReason? reason,
  }) {
    if (reason == null) {
      return 'Please pick a reason for your report.';
    }
    final clean = (raw ?? '').trim();
    if (clean.length > maxDetailsLength) {
      return 'Keep your note under $maxDetailsLength characters.';
    }
    return null;
  }

  static bool isValid({
    required CommunityReportReason? reason,
    String? details,
  }) =>
      reason != null && validateDetails(details, reason: reason) == null;
}

@immutable
class CommunityReportItem {
  const CommunityReportItem({
    required this.id,
    required this.reporterId,
    this.reporterNickname,
    this.reporterAvatarUrl,
    required this.targetType,
    this.postId,
    this.commentId,
    required this.reason,
    this.details = '',
    this.status = CommunityReportStatus.open,
    required this.createdAt,
    this.targetPreview = '',
    this.targetAuthorId,
    this.targetAuthorNickname,
    this.targetExists = false,
  });

  final String id;
  final String reporterId;
  final String? reporterNickname;
  final String? reporterAvatarUrl;
  final CommunityReportTargetType targetType;
  final String? postId;
  final String? commentId;
  final CommunityReportReason reason;
  final String details;
  final CommunityReportStatus status;
  final DateTime createdAt;
  final String targetPreview;
  final String? targetAuthorId;
  final String? targetAuthorNickname;
  final bool targetExists;

  String get reporterLabel =>
      (reporterNickname != null && reporterNickname!.trim().isNotEmpty)
      ? reporterNickname!.trim()
      : 'Dearly User';

  String get targetAuthorLabel =>
      (targetAuthorNickname != null && targetAuthorNickname!.trim().isNotEmpty)
      ? targetAuthorNickname!.trim()
      : 'Community Member';

  bool get canJumpToPost => postId != null && postId!.isNotEmpty && targetExists;

  factory CommunityReportItem.fromJson(Map<String, dynamic> json) {
    return CommunityReportItem(
      id: json['id'] as String,
      reporterId: json['reporter_id'] as String,
      reporterNickname: json['reporter_nickname'] as String?,
      reporterAvatarUrl: json['reporter_avatar_url'] as String?,
      targetType: CommunityReportTargetType.fromDbValue(
        json['target_type'] as String?,
      ),
      postId: json['post_id'] as String?,
      commentId: json['comment_id'] as String?,
      reason: CommunityReportReason.fromDbValue(json['reason'] as String?),
      details: (json['details'] as String? ?? '').trim(),
      status: CommunityReportStatus.fromDbValue(json['status'] as String?),
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      targetPreview: (json['target_preview'] as String? ?? '').trim(),
      targetAuthorId: json['target_author_id'] as String?,
      targetAuthorNickname: json['target_author_nickname'] as String?,
      targetExists: json['target_exists'] == true,
    );
  }

  CommunityReportItem copyWith({
    CommunityReportStatus? status,
    bool? targetExists,
  }) {
    return CommunityReportItem(
      id: id,
      reporterId: reporterId,
      reporterNickname: reporterNickname,
      reporterAvatarUrl: reporterAvatarUrl,
      targetType: targetType,
      postId: postId,
      commentId: commentId,
      reason: reason,
      details: details,
      status: status ?? this.status,
      createdAt: createdAt,
      targetPreview: targetPreview,
      targetAuthorId: targetAuthorId,
      targetAuthorNickname: targetAuthorNickname,
      targetExists: targetExists ?? this.targetExists,
    );
  }
}
