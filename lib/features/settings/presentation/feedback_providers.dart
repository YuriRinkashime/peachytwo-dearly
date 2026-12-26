import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/feedback_repository.dart';
import '../domain/feedback_models.dart';

/// Calls `is_app_developer()` on Supabase. Strictly returns `false` when
/// unauthenticated, offline, or for any non-developer user.
final isAppDeveloperProvider = FutureProvider<bool>((ref) async {
  final user = ref.watch(currentUserProvider);
  final repo = ref.watch(feedbackRepositoryProvider);
  if (user == null || repo == null) return false;
  try {
    return await repo.isAppDeveloper();
  } catch (_) {
    return false;
  }
});

class DeveloperFeedbackController extends AsyncNotifier<List<AppFeedbackItem>> {
  @override
  Future<List<AppFeedbackItem>> build() async {
    final isDev = await ref.watch(isAppDeveloperProvider.future);
    final repo = ref.watch(feedbackRepositoryProvider);
    if (!isDev || repo == null) return const [];
    return repo.fetchDeveloperFeedback();
  }

  Future<void> refresh() async {
    final isDev = ref.read(isAppDeveloperProvider).asData?.value ?? false;
    final repo = ref.read(feedbackRepositoryProvider);
    if (!isDev || repo == null) return;
    state = await AsyncValue.guard(() => repo.fetchDeveloperFeedback());
  }

  Future<void> updateStatus(String feedbackId, FeedbackStatus status) async {
    final repo = ref.read(feedbackRepositoryProvider);
    final previous = state.asData?.value ?? const <AppFeedbackItem>[];
    state = AsyncData([
      for (final item in previous)
        if (item.id == feedbackId) item.copyWith(status: status) else item,
    ]);
    if (repo == null) return;
    try {
      await repo.updateStatus(feedbackId: feedbackId, status: status);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> deleteItem(String feedbackId) async {
    final repo = ref.read(feedbackRepositoryProvider);
    final previous = state.asData?.value ?? const <AppFeedbackItem>[];
    state = AsyncData(previous.where((i) => i.id != feedbackId).toList());
    if (repo == null) return;
    try {
      await repo.deleteFeedback(feedbackId);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }
}

final developerFeedbackProvider =
    AsyncNotifierProvider<DeveloperFeedbackController, List<AppFeedbackItem>>(
      DeveloperFeedbackController.new,
    );
