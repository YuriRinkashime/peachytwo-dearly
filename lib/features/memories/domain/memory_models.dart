import 'package:material_ui/material_ui.dart';

enum MemoryFeedTab {
  ourMemories(label: 'Our Memories'),
  community(label: 'Community');

  const MemoryFeedTab({required this.label});
  final String label;
}

enum MemoryVisibility {
  private(
    dbValue: 'private',
    label: 'Just Us',
    subtitle: 'Only visible to you and your partner',
  ),
  public(
    dbValue: 'public',
    label: 'Public',
    subtitle: 'Shared warmly on the Community feed',
  );

  const MemoryVisibility({
    required this.dbValue,
    required this.label,
    required this.subtitle,
  });

  final String dbValue;
  final String label;
  final String subtitle;

  static MemoryVisibility fromDbValue(String? value) {
    if (value == 'public') return MemoryVisibility.public;
    return MemoryVisibility.private;
  }
}

@immutable
class MemoryAuthor {
  const MemoryAuthor({
    required this.id,
    this.nickname,
    this.avatarUrl,
  });

  final String id;
  final String? nickname;
  final String? avatarUrl;

  String get displayName =>
      (nickname != null && nickname!.trim().isNotEmpty)
          ? nickname!.trim()
          : 'Dearly Couple';

  factory MemoryAuthor.fromJson(Map<String, dynamic> json) {
    return MemoryAuthor(
      id: json['id'] as String,
      nickname: json['nickname'] as String?,
      avatarUrl: json['avatar_url'] as String?,
    );
  }
}

@immutable
class MemoryPost {
  const MemoryPost({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.caption,
    this.photoPath,
    required this.visibility,
    required this.memoryDate,
    required this.createdAt,
  });

  static const int maxCaptionLength = 600;
  static const List<String> reactionEmojis = ['❤️', '🥺', '😂', '✨', '🔥'];

  final String id;
  final String coupleId;
  final String authorId;
  final String caption;
  final String? photoPath;
  final MemoryVisibility visibility;
  final DateTime memoryDate;
  final DateTime createdAt;

  bool get isPublic => visibility == MemoryVisibility.public;
  bool get hasPhoto => photoPath != null && photoPath!.trim().isNotEmpty;
  bool isOwnedBy(String? userId) => userId != null && userId == authorId;

  static bool isValidDraft({required String caption, String? photoPath}) {
    final hasText = caption.trim().isNotEmpty && caption.length <= maxCaptionLength;
    final hasImage = photoPath != null && photoPath.trim().isNotEmpty;
    if (caption.length > maxCaptionLength) return false;
    return hasText || hasImage;
  }

  factory MemoryPost.fromJson(Map<String, dynamic> json) {
    final rawDate = json['memory_date'] as String?;
    final parsedDate = rawDate != null ? DateTime.tryParse(rawDate) : null;
    final created =
        DateTime.tryParse((json['created_at'] as String?) ?? '')?.toUtc() ??
        DateTime.now().toUtc();
    return MemoryPost(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      authorId: json['author_id'] as String,
      caption: (json['caption'] as String?) ?? '',
      photoPath: json['photo_path'] as String?,
      visibility: MemoryVisibility.fromDbValue(json['visibility'] as String?),
      memoryDate: parsedDate ?? created.toLocal(),
      createdAt: created,
    );
  }

  MemoryPost copyWith({
    String? caption,
    String? photoPath,
    MemoryVisibility? visibility,
    DateTime? memoryDate,
  }) {
    return MemoryPost(
      id: id,
      coupleId: coupleId,
      authorId: authorId,
      caption: caption ?? this.caption,
      photoPath: photoPath ?? this.photoPath,
      visibility: visibility ?? this.visibility,
      memoryDate: memoryDate ?? this.memoryDate,
      createdAt: createdAt,
    );
  }
}

@immutable
class MemoryComment {
  const MemoryComment({
    required this.id,
    required this.postId,
    this.parentCommentId,
    required this.authorId,
    required this.body,
    required this.createdAt,
  });

  static const int maxBodyLength = 300;

  final String id;
  final String postId;
  final String? parentCommentId;
  final String authorId;
  final String body;
  final DateTime createdAt;

  bool canDelete({required String? userId, required String postAuthorId}) {
    if (userId == null) return false;
    return userId == authorId || userId == postAuthorId;
  }

  factory MemoryComment.fromJson(Map<String, dynamic> json) {
    return MemoryComment(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      parentCommentId: json['parent_comment_id'] as String?,
      authorId: json['author_id'] as String,
      body: (json['body'] as String?) ?? '',
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

@immutable
class MemoryReaction {
  const MemoryReaction({
    required this.id,
    required this.postId,
    required this.userId,
    required this.emoji,
    required this.createdAt,
  });

  final String id;
  final String postId;
  final String userId;
  final String emoji;
  final DateTime createdAt;

  factory MemoryReaction.fromJson(Map<String, dynamic> json) {
    return MemoryReaction(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      userId: json['user_id'] as String,
      emoji: (json['emoji'] as String?) ?? '❤️',
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }
}

@immutable
class MemoryCommentThread {
  const MemoryCommentThread({
    required this.root,
    required this.replies,
  });

  final MemoryComment root;
  final List<MemoryComment> replies;
}

/// Pure helpers for visibility filtering, reaction aggregation, and nested
/// comment threading.
abstract final class MemoryFeedLogic {
  static List<MemoryPost> filterForTab({
    required List<MemoryPost> posts,
    required MemoryFeedTab tab,
    required String? coupleId,
  }) {
    final filtered = switch (tab) {
      MemoryFeedTab.ourMemories => posts
          .where((p) => coupleId != null && p.coupleId == coupleId)
          .toList(),
      MemoryFeedTab.community => posts.where((p) => p.isPublic).toList(),
    };
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return filtered;
  }

  /// Organizes flat comments into chronological top-level threads with nested
  /// replies (flattening replies-of-replies cleanly under their root parent).
  static List<MemoryCommentThread> buildCommentThreads(
    List<MemoryComment> comments,
  ) {
    if (comments.isEmpty) return const [];
    final sorted = [...comments]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final byId = {for (final c in sorted) c.id: c};

    String? resolveRootId(MemoryComment comment) {
      var currentParent = comment.parentCommentId;
      final visited = <String>{comment.id};
      String? rootId;
      while (currentParent != null && !visited.contains(currentParent)) {
        visited.add(currentParent);
        final parent = byId[currentParent];
        if (parent == null) return null;
        rootId = parent.id;
        currentParent = parent.parentCommentId;
      }
      return rootId;
    }

    final roots = <MemoryComment>[];
    final repliesByRoot = <String, List<MemoryComment>>{};

    for (final comment in sorted) {
      final rootId = resolveRootId(comment);
      if (rootId == null) {
        roots.add(comment);
      } else {
        repliesByRoot.putIfAbsent(rootId, () => []).add(comment);
      }
    }

    return [
      for (final root in roots)
        MemoryCommentThread(
          root: root,
          replies: List.unmodifiable(repliesByRoot[root.id] ?? const []),
        ),
    ];
  }

  static Map<String, int> reactionCounts(List<MemoryReaction> reactions) {
    final counts = <String, int>{};
    for (final r in reactions) {
      counts[r.emoji] = (counts[r.emoji] ?? 0) + 1;
    }
    return counts;
  }

  static String? myReactionEmoji(
    List<MemoryReaction> reactions,
    String? userId,
  ) {
    if (userId == null) return null;
    for (final r in reactions) {
      if (r.userId == userId) return r.emoji;
    }
    return null;
  }
}
