import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../onboarding/domain/couple_models.dart';
import '../domain/memory_models.dart';

class MemoriesRepository {
  MemoriesRepository(this._client);

  final SupabaseClient _client;

  Future<List<MemoryPost>> fetchVisiblePosts({int limit = 80}) async {
    final rows = await _client
        .from('memory_posts')
        .select()
        .order('created_at', ascending: false)
        .limit(limit);
    return rows.map(MemoryPost.fromJson).toList();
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
    required DateTime memoryDate,
  }) async {
    final row = await _client
        .from('memory_posts')
        .insert({
          'couple_id': coupleId,
          'author_id': authorId,
          'caption': caption.trim(),
          'photo_path': photoPath,
          'visibility': visibility.dbValue,
          'memory_date': formatSqlDate(memoryDate),
        })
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
        .insert({
          'post_id': postId,
          'author_id': authorId,
          'body': body.trim(),
          'parent_comment_id': ?parentCommentId,
        })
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

  RealtimeChannel subscribeToMemories({
    required String coupleId,
    required void Function() onChange,
  }) {
    final channel = _client.channel('memories-feed-$coupleId');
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
