import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/storage/dearly_media_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../../settings/presentation/feedback_providers.dart';
import '../data/memories_repository.dart';
import '../domain/community_moderation_models.dart';
import '../domain/memory_models.dart';

@immutable
class MemoriesFeedState {
  const MemoriesFeedState({
    this.posts = const [],
    this.commentsByPost = const {},
    this.reactionsByPost = const {},
    this.authorsById = const {},
  });

  final List<MemoryPost> posts;
  final Map<String, List<MemoryComment>> commentsByPost;
  final Map<String, List<MemoryReaction>> reactionsByPost;
  final Map<String, MemoryAuthor> authorsById;

  List<MemoryComment> commentsFor(String postId) =>
      commentsByPost[postId] ?? const [];

  List<MemoryReaction> reactionsFor(String postId) =>
      reactionsByPost[postId] ?? const [];

  MemoriesFeedState copyWith({
    List<MemoryPost>? posts,
    Map<String, List<MemoryComment>>? commentsByPost,
    Map<String, List<MemoryReaction>>? reactionsByPost,
    Map<String, MemoryAuthor>? authorsById,
  }) {
    return MemoriesFeedState(
      posts: posts ?? this.posts,
      commentsByPost: commentsByPost ?? this.commentsByPost,
      reactionsByPost: reactionsByPost ?? this.reactionsByPost,
      authorsById: authorsById ?? this.authorsById,
    );
  }
}

final memoriesCurrentUserIdProvider = Provider<String?>((ref) {
  final session = ref.watch(coupleSessionProvider).asData?.value;
  return session?.profile?.id ?? ref.watch(currentUserProvider)?.id;
});

class MemoriesController extends AsyncNotifier<MemoriesFeedState> {
  Timer? _realtimeDebounce;

  @override
  Future<MemoriesFeedState> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(memoriesRepositoryProvider);
    if (coupleId == null || repo == null) return const MemoriesFeedState();

    final channel = repo.subscribeToMemories(
      coupleId: coupleId,
      onChange: _scheduleRefresh,
    );
    ref.onDispose(() {
      _realtimeDebounce?.cancel();
      unawaited(repo.unsubscribeChannel(channel));
    });

    return _loadAll(repo);
  }

  void _scheduleRefresh() {
    _realtimeDebounce?.cancel();
    _realtimeDebounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(refresh());
    });
  }

  Future<MemoriesFeedState> _loadAll(MemoriesRepository repo) async {
    final posts = await repo.fetchVisiblePosts();
    final postIds = posts.map((p) => p.id).toList();
    final results = await Future.wait([
      repo.fetchCommentsForPosts(postIds),
      repo.fetchReactionsForPosts(postIds),
    ]);
    final comments = results[0] as List<MemoryComment>;
    final reactions = results[1] as List<MemoryReaction>;

    final userIds = <String>{
      for (final p in posts) p.authorId,
      for (final c in comments) c.authorId,
    };

    final authors = <String, MemoryAuthor>{};
    final session = ref.read(coupleSessionProvider).asData?.value;
    if (session?.profile != null) {
      final me = session!.profile!;
      authors[me.id] = MemoryAuthor(
        id: me.id,
        nickname: me.nickname,
        avatarUrl: me.avatarUrl,
      );
    }
    if (session?.partnerProfile != null) {
      final partner = session!.partnerProfile!;
      authors[partner.id] = MemoryAuthor(
        id: partner.id,
        nickname: partner.nickname,
        avatarUrl: partner.avatarUrl,
      );
    }

    final missingIds = userIds.difference(authors.keys.toSet());
    if (missingIds.isNotEmpty) {
      try {
        final fetched = await repo.fetchAuthorProfiles(missingIds);
        authors.addAll(fetched);
      } catch (_) {
        // Fallback to display name when profile lookup fails offline.
      }
    }

    final commentsByPost = <String, List<MemoryComment>>{};
    for (final c in comments) {
      commentsByPost.putIfAbsent(c.postId, () => []).add(c);
    }

    final reactionsByPost = <String, List<MemoryReaction>>{};
    for (final r in reactions) {
      reactionsByPost.putIfAbsent(r.postId, () => []).add(r);
    }

    // Batch-sign all feed photos & author avatars in a single request.
    final media = ref.read(dearlyMediaServiceProvider);
    if (media != null) {
      await media.prefetchSignedUrls([
        for (final p in posts) p.photoPath,
        for (final a in authors.values) a.avatarUrl,
      ]);
    }

    return MemoriesFeedState(
      posts: posts,
      commentsByPost: commentsByPost,
      reactionsByPost: reactionsByPost,
      authorsById: authors,
    );
  }

  Future<void> refresh() async {
    final repo = ref.read(memoriesRepositoryProvider);
    if (repo == null) return;
    state = await AsyncValue.guard(() => _loadAll(repo));
  }

  Future<MemoryPost> createPost({
    required String caption,
    XFile? photoFile,
    required MemoryVisibility visibility,
    CommunityCategory category = CommunityCategory.moments,
    required DateTime memoryDate,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final userId = ref.read(memoriesCurrentUserIdProvider);
    final repo = ref.read(memoriesRepositoryProvider);
    if (coupleId == null || userId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    String? uploadedPath;
    final media = ref.read(dearlyMediaServiceProvider);
    if (photoFile != null) {
      if (media == null) {
        throw StateError('Media upload is unavailable right now.');
      }
      uploadedPath = await media.uploadMemoryPhoto(
        coupleId: coupleId,
        file: photoFile,
      );
    }

    try {
      final created = await repo.createPost(
        coupleId: coupleId,
        authorId: userId,
        caption: caption,
        photoPath: uploadedPath,
        visibility: visibility,
        category: category,
        memoryDate: memoryDate,
      );
      final current = state.asData?.value ?? const MemoriesFeedState();
      final nextPosts = [
        created,
        for (final p in current.posts)
          if (p.id != created.id) p,
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state = AsyncData(current.copyWith(posts: nextPosts));
      return created;
    } catch (_) {
      if (uploadedPath != null && media != null) {
        unawaited(media.deleteObject(uploadedPath).catchError((_) {}));
      }
      rethrow;
    }
  }

  Future<void> toggleVisibility(MemoryPost post) async {
    final repo = ref.read(memoriesRepositoryProvider);
    if (repo == null) return;
    final nextVis = post.isPublic
        ? MemoryVisibility.private
        : MemoryVisibility.public;
    final updated = await repo.updateVisibility(
      postId: post.id,
      visibility: nextVis,
    );
    final current = state.asData?.value ?? const MemoriesFeedState();
    state = AsyncData(
      current.copyWith(
        posts: [
          for (final p in current.posts) p.id == post.id ? updated : p,
        ],
      ),
    );
  }

  Future<void> deletePost(MemoryPost post) async {
    final repo = ref.read(memoriesRepositoryProvider);
    if (repo == null) return;
    final current = state.asData?.value ?? const MemoriesFeedState();
    final nextPosts = current.posts.where((p) => p.id != post.id).toList();
    state = AsyncData(current.copyWith(posts: nextPosts));
    try {
      await repo.deletePost(post.id);
      if (post.photoPath != null) {
        final media = ref.read(dearlyMediaServiceProvider);
        unawaited(media?.deleteObject(post.photoPath!).catchError((_) {}));
      }
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }

  Future<void> toggleReaction({
    required String postId,
    required String emoji,
  }) async {
    final userId = ref.read(memoriesCurrentUserIdProvider);
    final repo = ref.read(memoriesRepositoryProvider);
    if (userId == null || repo == null) return;

    final current = state.asData?.value ?? const MemoriesFeedState();
    final existingList = current.reactionsFor(postId);
    final currentEmoji = MemoryFeedLogic.myReactionEmoji(existingList, userId);

    final nextReactionsMap = Map<String, List<MemoryReaction>>.from(
      current.reactionsByPost,
    );

    if (currentEmoji == emoji) {
      nextReactionsMap[postId] = existingList
          .where((r) => r.userId != userId)
          .toList();
      state = AsyncData(current.copyWith(reactionsByPost: nextReactionsMap));
      try {
        await repo.deleteReaction(postId: postId, userId: userId);
      } catch (_) {
        state = AsyncData(current);
        rethrow;
      }
    } else {
      final optimistic = MemoryReaction(
        id: 'temp-$postId-$userId',
        postId: postId,
        userId: userId,
        emoji: emoji,
        createdAt: DateTime.now().toUtc(),
      );
      nextReactionsMap[postId] = [
        for (final r in existingList)
          if (r.userId != userId) r,
        optimistic,
      ];
      state = AsyncData(current.copyWith(reactionsByPost: nextReactionsMap));
      try {
        final saved = await repo.upsertReaction(
          postId: postId,
          userId: userId,
          emoji: emoji,
        );
        final latest = state.asData?.value ?? current;
        final latestMap = Map<String, List<MemoryReaction>>.from(
          latest.reactionsByPost,
        );
        latestMap[postId] = [
          for (final r in latest.reactionsFor(postId))
            if (r.userId != userId) r,
          saved,
        ];
        state = AsyncData(latest.copyWith(reactionsByPost: latestMap));
      } catch (_) {
        state = AsyncData(current);
        rethrow;
      }
    }
  }

  Future<MemoryComment> addComment({
    required String postId,
    required String body,
    String? parentCommentId,
  }) async {
    final userId = ref.read(memoriesCurrentUserIdProvider);
    final repo = ref.read(memoriesRepositoryProvider);
    if (userId == null || repo == null) {
      throw StateError('Sign in to add a comment.');
    }

    final created = await repo.addComment(
      postId: postId,
      authorId: userId,
      body: body,
      parentCommentId: parentCommentId,
    );
    final current = state.asData?.value ?? const MemoriesFeedState();
    final nextCommentsMap = Map<String, List<MemoryComment>>.from(
      current.commentsByPost,
    );
    nextCommentsMap[postId] = [
      for (final c in current.commentsFor(postId))
        if (c.id != created.id) c,
      created,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    state = AsyncData(current.copyWith(commentsByPost: nextCommentsMap));
    return created;
  }

  Future<void> deleteComment({
    required String postId,
    required String commentId,
  }) async {
    final repo = ref.read(memoriesRepositoryProvider);
    if (repo == null) return;
    final current = state.asData?.value ?? const MemoriesFeedState();
    final nextCommentsMap = Map<String, List<MemoryComment>>.from(
      current.commentsByPost,
    );
    nextCommentsMap[postId] = current
        .commentsFor(postId)
        .where((c) => c.id != commentId && c.parentCommentId != commentId)
        .toList();
    state = AsyncData(current.copyWith(commentsByPost: nextCommentsMap));
    try {
      await repo.deleteComment(commentId);
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }

  Future<void> reportCommunityPost({
    required MemoryPost post,
    required CommunityReportReason reason,
    String details = '',
  }) async {
    if (!post.isPublic) {
      throw StateError('Only public Community posts can be reported.');
    }
    final userId = ref.read(memoriesCurrentUserIdProvider);
    final repo = ref.read(memoriesRepositoryProvider);
    if (userId == null || repo == null) {
      throw StateError('Sign in to report a post.');
    }
    await repo.submitCommunityReport(
      reporterId: userId,
      targetType: CommunityReportTargetType.post,
      postId: post.id,
      reason: reason,
      details: details,
      targetPreview: post.caption.trim().isNotEmpty
          ? post.caption.trim()
          : '[Photo post]',
    );
  }

  Future<void> reportCommunityComment({
    required MemoryPost post,
    required MemoryComment comment,
    required CommunityReportReason reason,
    String details = '',
  }) async {
    if (!post.isPublic) {
      throw StateError('Only public Community comments can be reported.');
    }
    final userId = ref.read(memoriesCurrentUserIdProvider);
    final repo = ref.read(memoriesRepositoryProvider);
    if (userId == null || repo == null) {
      throw StateError('Sign in to report a comment.');
    }
    await repo.submitCommunityReport(
      reporterId: userId,
      targetType: CommunityReportTargetType.comment,
      postId: post.id,
      commentId: comment.id,
      reason: reason,
      details: details,
      targetPreview: comment.body.trim(),
    );
  }

  Future<void> modDeletePost(MemoryPost post) async {
    if (!post.isPublic) {
      throw StateError('Only public Community posts can be mod-deleted.');
    }
    final repo = ref.read(memoriesRepositoryProvider);
    if (repo == null) return;
    final current = state.asData?.value ?? const MemoriesFeedState();
    final nextPosts = current.posts.where((p) => p.id != post.id).toList();
    state = AsyncData(current.copyWith(posts: nextPosts));
    try {
      final deletedPhotoPath = await repo.developerDeleteCommunityPost(post.id);
      final cleanupPath = deletedPhotoPath ?? post.photoPath;
      if (cleanupPath != null && cleanupPath.isNotEmpty) {
        final media = ref.read(dearlyMediaServiceProvider);
        unawaited(media?.deleteObject(cleanupPath).catchError((_) {}));
      }
      unawaited(ref.read(developerCommunityReportsProvider.notifier).refresh());
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }

  Future<void> modDeleteComment({
    required String postId,
    required String commentId,
  }) async {
    final repo = ref.read(memoriesRepositoryProvider);
    if (repo == null) return;
    final current = state.asData?.value ?? const MemoriesFeedState();
    final nextCommentsMap = Map<String, List<MemoryComment>>.from(
      current.commentsByPost,
    );
    nextCommentsMap[postId] = current
        .commentsFor(postId)
        .where((c) => c.id != commentId && c.parentCommentId != commentId)
        .toList();
    state = AsyncData(current.copyWith(commentsByPost: nextCommentsMap));
    try {
      await repo.developerDeleteCommunityComment(commentId);
      unawaited(ref.read(developerCommunityReportsProvider.notifier).refresh());
    } catch (_) {
      state = AsyncData(current);
      rethrow;
    }
  }
}

final memoriesProvider =
    AsyncNotifierProvider<MemoriesController, MemoriesFeedState>(
      MemoriesController.new,
    );

class DeveloperCommunityReportsController
    extends AsyncNotifier<List<CommunityReportItem>> {
  @override
  Future<List<CommunityReportItem>> build() async {
    final isDev = await ref.watch(isAppDeveloperProvider.future);
    final repo = ref.watch(memoriesRepositoryProvider);
    if (!isDev || repo == null) return const [];
    return repo.fetchDeveloperCommunityReports();
  }

  Future<void> refresh() async {
    final isDev = ref.read(isAppDeveloperProvider).asData?.value ?? false;
    final repo = ref.read(memoriesRepositoryProvider);
    if (!isDev || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchDeveloperCommunityReports());
  }

  Future<void> updateStatus(
    String reportId,
    CommunityReportStatus status,
  ) async {
    final repo = ref.read(memoriesRepositoryProvider);
    final previous = state.asData?.value ?? const <CommunityReportItem>[];
    state = AsyncData([
      for (final item in previous)
        if (item.id == reportId) item.copyWith(status: status) else item,
    ]);
    if (repo == null) return;
    try {
      await repo.updateCommunityReportStatus(
        reportId: reportId,
        status: status,
      );
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> modDeleteReportedTarget(CommunityReportItem report) async {
    final repo = ref.read(memoriesRepositoryProvider);
    if (repo == null) return;

    if (report.targetType == CommunityReportTargetType.comment &&
        report.commentId != null) {
      await repo.developerDeleteCommunityComment(report.commentId!);
    } else if (report.postId != null) {
      final photoPath = await repo.developerDeleteCommunityPost(report.postId!);
      if (photoPath != null && photoPath.isNotEmpty) {
        final media = ref.read(dearlyMediaServiceProvider);
        unawaited(media?.deleteObject(photoPath).catchError((_) {}));
      }
    }

    final previous = state.asData?.value ?? const <CommunityReportItem>[];
    state = AsyncData([
      for (final item in previous)
        if (item.id == report.id ||
            (report.targetType == CommunityReportTargetType.post &&
                report.postId != null &&
                item.postId == report.postId) ||
            (report.targetType == CommunityReportTargetType.comment &&
                report.commentId != null &&
                item.commentId == report.commentId))
          item.copyWith(
            status: CommunityReportStatus.removed,
            targetExists: false,
          )
        else
          item,
    ]);
    unawaited(ref.read(memoriesProvider.notifier).refresh());
  }
}

final developerCommunityReportsProvider =
    AsyncNotifierProvider<
      DeveloperCommunityReportsController,
      List<CommunityReportItem>
    >(DeveloperCommunityReportsController.new);
