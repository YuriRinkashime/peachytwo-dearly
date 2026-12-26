import 'package:material_ui/material_ui.dart';

enum FeedbackCategory {
  bug(
    dbValue: 'bug',
    label: 'Report a Bug',
    shortLabel: 'Bug',
    emoji: '🐛',
    hint: 'What happened and how can we reproduce it?',
  ),
  suggestion(
    dbValue: 'suggestion',
    label: 'Give a Suggestion',
    shortLabel: 'Suggestion',
    emoji: '💡',
    hint: 'Share a feature idea or cozy tweak you’d love to see!',
  ),
  feedback(
    dbValue: 'feedback',
    label: 'General Feedback',
    shortLabel: 'Feedback',
    emoji: '💌',
    hint: 'Tell us how Dearly feels for you and your partner.',
  );

  const FeedbackCategory({
    required this.dbValue,
    required this.label,
    required this.shortLabel,
    required this.emoji,
    required this.hint,
  });

  final String dbValue;
  final String label;
  final String shortLabel;
  final String emoji;
  final String hint;

  static FeedbackCategory fromDbValue(String? value) {
    for (final c in FeedbackCategory.values) {
      if (c.dbValue == value) return c;
    }
    return FeedbackCategory.feedback;
  }
}

enum FeedbackStatus {
  newReport(dbValue: 'new', label: 'New', emoji: '✨'),
  reviewed(dbValue: 'reviewed', label: 'Reviewed', emoji: '👀'),
  resolved(dbValue: 'resolved', label: 'Resolved', emoji: '✅');

  const FeedbackStatus({
    required this.dbValue,
    required this.label,
    required this.emoji,
  });

  final String dbValue;
  final String label;
  final String emoji;

  static FeedbackStatus fromDbValue(String? value) {
    for (final s in FeedbackStatus.values) {
      if (s.dbValue == value) return s;
    }
    return FeedbackStatus.newReport;
  }
}

/// Pure validation logic for [FeedbackReportSheet].
abstract final class FeedbackDraftValidator {
  static const int maxSubjectLength = 100;
  static const int maxMessageLength = 1500;
  static const int minMessageLength = 5;

  static String? validateSubject(String? raw) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) {
      return 'Please add a short subject.';
    }
    if (clean.length > maxSubjectLength) {
      return 'Keep the subject under $maxSubjectLength characters.';
    }
    return null;
  }

  static String? validateMessage(String? raw) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) {
      return 'Please tell us a few details.';
    }
    if (clean.length < minMessageLength) {
      return 'Please write at least $minMessageLength characters.';
    }
    if (clean.length > maxMessageLength) {
      return 'Keep your message under $maxMessageLength characters.';
    }
    return null;
  }

  static bool isValid({required String subject, required String message}) =>
      validateSubject(subject) == null && validateMessage(message) == null;
}

@immutable
class AppFeedbackItem {
  const AppFeedbackItem({
    required this.id,
    required this.userId,
    this.coupleId,
    required this.category,
    required this.subject,
    required this.message,
    this.appVersion = '',
    this.deviceInfo = '',
    this.status = FeedbackStatus.newReport,
    required this.createdAt,
    this.submitterNickname,
    this.submitterAvatarUrl,
  });

  final String id;
  final String userId;
  final String? coupleId;
  final FeedbackCategory category;
  final String subject;
  final String message;
  final String appVersion;
  final String deviceInfo;
  final FeedbackStatus status;
  final DateTime createdAt;
  final String? submitterNickname;
  final String? submitterAvatarUrl;

  String get submitterLabel =>
      (submitterNickname != null && submitterNickname!.trim().isNotEmpty)
      ? submitterNickname!.trim()
      : 'Dearly User';

  factory AppFeedbackItem.fromJson(Map<String, dynamic> json) {
    return AppFeedbackItem(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      coupleId: json['couple_id'] as String?,
      category: FeedbackCategory.fromDbValue(json['category'] as String?),
      subject: (json['subject'] as String? ?? '').trim(),
      message: (json['message'] as String? ?? '').trim(),
      appVersion: (json['app_version'] as String? ?? '').trim(),
      deviceInfo: (json['device_info'] as String? ?? '').trim(),
      status: FeedbackStatus.fromDbValue(json['status'] as String?),
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      submitterNickname: json['submitter_nickname'] as String?,
      submitterAvatarUrl: json['submitter_avatar_url'] as String?,
    );
  }

  AppFeedbackItem copyWith({FeedbackStatus? status}) {
    return AppFeedbackItem(
      id: id,
      userId: userId,
      coupleId: coupleId,
      category: category,
      subject: subject,
      message: message,
      appVersion: appVersion,
      deviceInfo: deviceInfo,
      status: status ?? this.status,
      createdAt: createdAt,
      submitterNickname: submitterNickname,
      submitterAvatarUrl: submitterAvatarUrl,
    );
  }
}
