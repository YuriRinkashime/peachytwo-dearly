import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../onboarding/domain/couple_models.dart';
import '../domain/community_moderation_models.dart';
import '../domain/memory_models.dart';

class MemoriesRepository {
  MemoriesRepository(this._client);

  final SupabaseClient _client;

  /// Builds the exact insert payload for `memory_posts` (exposed for testing).
  static Map<String, dynamic> buildCreatePostPayload({
    required String coupleId,
    required String authorId,
    required String caption,
    String? photoPath,
    required MemoryVisibility visibility,
    CommunityCategory category = CommunityCategory.moments,
    required DateTime memoryDate,
  }) {
    final cleanPhoto = photoPath?.trim();
    return {
      'couple_id': coupleId,
      'author_id': authorId,
      'caption': caption.trim(),
      if (cleanPhoto != null && cleanPhoto.isNotEmpty) 'photo_path': cleanPhoto,
      'visibility': visibility.dbValue,
      // Category is only meaningful on public Community posts.
      'category': visibility == MemoryVisibility.public
          ? category.dbValue
          : CommunityCategory.moments.dbValue,
      'memory_date': formatSqlDate(memoryDate),
    };
  }

  /// Builds the exact insert payload for `memory_comments` (exposed for testing).
  static Map<String, dynamic> buildAddCommentPayload({
    required String postId,
    required String authorId,
    required String body,
    String? parentCommentId,
  }) {
    final cleanParent = parentCommentId?.trim();
    return {
      'post_id': postId,
      'author_id': authorId,
      'body': body.trim(),
      if (cleanParent != null && cleanParent.isNotEmpty)
        'parent_comment_id': cleanParent,
    };
  }

  Future<List<MemoryPost>> fetchVisiblePosts({int limit = 120}) async {
    final rows = await _client
        .from('memory_posts')
        .select()
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(MemoryPost.fromJson).toList();
  }

  Future<MemoryPost?> fetchPostById(String postId) async {
    final row = await _client
        .from('memory_posts')
        .select()
        .eq('id', postId)
        .maybeSingle();
    return row == null ? null : MemoryPost.fromJson(row);
  }

  Future<List<MemoryComment>> fetchCommentsForPosts(
    List<String> postIds,
  ) async {
    if (postIds.isEmpty) return const [];
    final rows = await _client
        .from('memory_comments')
        .select()
        .inFilter('post_id', postIds)
        .order('created_at', ascending: true);
    return rows.map(MemoryComment.fromJson).toList();
  }

  Future<List<MemoryReaction>> fetchReactionsForPosts(
    List<String> postIds,
  ) async {
    if (postIds.isEmpty) return const [];
    final rows = await _client
        .from('memory_reactions')
        .select()
        .inFilter('post_id', postIds);
    return rows.map(MemoryReaction.fromJson).toList();
  }

  Future<Map<String, MemoryAuthor>> fetchAuthorProfiles(
    Set<String> userIds,
  ) async {
    if (userIds.isEmpty) return const {};
    final result = await _client.rpc<List<dynamic>>(
      'get_memory_author_profiles',
      params: {'p_user_ids': userIds.toList()},
    );
    final map = <String, MemoryAuthor>{};
    for (final item in result) {
      if (item is Map<String, dynamic>) {
        final author = MemoryAuthor.fromJson(item);
        map[author.id] = author;
      }
    }
    return map;
  }

  Future<MemoryPost> createPost({
    required String coupleId,
    required String authorId,
    required String caption,
    String? photoPath,
    required MemoryVisibility visibility,
    CommunityCategory category = CommunityCategory.moments,
    required DateTime memoryDate,
  }) async {
    final row = await _client
        .from('memory_posts')
        .insert(
          buildCreatePostPayload(
            coupleId: coupleId,
            authorId: authorId,
            caption: caption,
            photoPath: photoPath,
            visibility: visibility,
            category: category,
            memoryDate: memoryDate,
          ),
        )
        .select()
        .single();
    return MemoryPost.fromJson(row);
  }

  Future<MemoryPost> updateVisibility({
    required String postId,
    required MemoryVisibility visibility,
  }) async {
    final row = await _client
        .from('memory_posts')
        .update({'visibility': visibility.dbValue})
        .eq('id', postId)
        .select()
        .single();
    return MemoryPost.fromJson(row);
  }

  Future<void> deletePost(String postId) async {
    await _client.from('memory_posts').delete().eq('id', postId);
  }

  Future<MemoryComment> addComment({
    required String postId,
    required String authorId,
    required String body,
    String? parentCommentId,
  }) async {
    final row = await _client
        .from('memory_comments')
        .insert(
          buildAddCommentPayload(
            postId: postId,
            authorId: authorId,
            body: body,
            parentCommentId: parentCommentId,
          ),
        )
        .select()
        .single();
    return MemoryComment.fromJson(row);
  }

  Future<void> deleteComment(String commentId) async {
    await _client.from('memory_comments').delete().eq('id', commentId);
  }

  Future<MemoryReaction> upsertReaction({
    required String postId,
    required String userId,
    required String emoji,
  }) async {
    final row = await _client
        .from('memory_reactions')
        .upsert(
          {
            'post_id': postId,
            'user_id': userId,
            'emoji': emoji,
          },
          onConflict: 'post_id,user_id',
        )
        .select()
        .single();
    return MemoryReaction.fromJson(row);
  }

  Future<void> deleteReaction({
    required String postId,
    required String userId,
  }) async {
    await _client
        .from('memory_reactions')
        .delete()
        .eq('post_id', postId)
        .eq('user_id', userId);
  }

  /// Submits a report against a public Community post or comment.
  Future<void> submitCommunityReport({
    required String reporterId,
    required CommunityReportTargetType targetType,
    String? postId,
    String? commentId,
    required CommunityReportReason reason,
    String details = '',
    String targetPreview = '',
  }) async {
    final cleanPreview = targetPreview.trim();
    await _client.from('community_reports').insert({
      'reporter_id': reporterId,
      'target_type': targetType.dbValue,
      if (postId != null && postId.isNotEmpty) 'post_id': postId,
      if (commentId != null && commentId.isNotEmpty) 'comment_id': commentId,
      'reason': reason.dbValue,
      'details': details.trim(),
      'target_preview': cleanPreview.length > 300
          ? cleanPreview.substring(0, 300)
          : cleanPreview,
    });
  }

  /// Developer-only mod deletion of a public Community post.
  /// Returns the deleted post's `photo_path` (if any) for Storage cleanup.
  Future<String?> developerDeleteCommunityPost(String postId) async {
    final raw = await _client.rpc<Object?>(
      'developer_delete_community_post',
      params: {'p_post_id': postId},
    );
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    return null;
  }

  /// Developer-only mod deletion of a comment on a public Community post.
  Future<void> developerDeleteCommunityComment(String commentId) async {
    await _client.rpc<Object?>(
      'developer_delete_community_comment',
      params: {'p_comment_id': commentId},
    );
  }

  /// Developer-only listing of Community moderation reports.
  Future<List<CommunityReportItem>> fetchDeveloperCommunityReports({
    CommunityReportStatus? status,
  }) async {
    final raw = await _client.rpc<List<dynamic>>(
      'list_developer_community_reports',
      params: {'p_status': status?.dbValue},
    );
    return [
      for (final row in raw)
        if (row is Map)
          CommunityReportItem.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  /// Developer-only status update for a Community moderation report.
  Future<void> updateCommunityReportStatus({
    required String reportId,
    required CommunityReportStatus status,
  }) async {
    await _client
        .from('community_reports')
        .update({'status': status.dbValue})
        .eq('id', reportId);
  }

  RealtimeChannel subscribeToMemories({
    required String coupleId,
    required void Function() onChange,
  }) {
    final channel = _client.channel('memories-community-feed-$coupleId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'memory_posts',
          callback: (_) => onChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'memory_comments',
          callback: (_) => onChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'memory_reactions',
          callback: (_) => onChange(),
        )
        .subscribe();
    return channel;
  }

  Future<void> unsubscribeChannel(RealtimeChannel channel) {
    return _client.removeChannel(channel);
  }
}

final memoriesRepositoryProvider = Provider<MemoriesRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return MemoriesRepository(client);
});
