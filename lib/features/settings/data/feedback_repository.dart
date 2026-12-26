import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../domain/feedback_models.dart';

class FeedbackRepository {
  FeedbackRepository(this._client);

  final SupabaseClient _client;

  Future<bool> isAppDeveloper() async {
    final raw = await _client.rpc<Object?>('is_app_developer');
    return raw == true;
  }

  Future<void> submitFeedback({
    required String userId,
    String? coupleId,
    required FeedbackCategory category,
    required String subject,
    required String message,
    required String appVersion,
    required String deviceInfo,
  }) async {
    await _client.from('app_feedback').insert({
      'user_id': userId,
      if (coupleId != null && coupleId.isNotEmpty) 'couple_id': coupleId,
      'category': category.dbValue,
      'subject': subject.trim(),
      'message': message.trim(),
      'app_version': appVersion.trim(),
      'device_info': deviceInfo.trim(),
    });
  }

  Future<List<AppFeedbackItem>> fetchDeveloperFeedback({
    FeedbackCategory? category,
    FeedbackStatus? status,
  }) async {
    final raw = await _client.rpc<List<dynamic>>(
      'list_developer_feedback',
      params: {
        'p_category': category?.dbValue,
        'p_status': status?.dbValue,
      },
    );
    return [
      for (final row in raw)
        if (row is Map)
          AppFeedbackItem.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<void> updateStatus({
    required String feedbackId,
    required FeedbackStatus status,
  }) async {
    await _client
        .from('app_feedback')
        .update({'status': status.dbValue})
        .eq('id', feedbackId);
  }

  Future<void> deleteFeedback(String feedbackId) async {
    await _client.from('app_feedback').delete().eq('id', feedbackId);
  }
}

final feedbackRepositoryProvider = Provider<FeedbackRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return FeedbackRepository(client);
});
