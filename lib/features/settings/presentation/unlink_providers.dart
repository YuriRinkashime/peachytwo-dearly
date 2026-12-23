import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../data/unlink_repository.dart';
import '../domain/unlink_models.dart';

class PendingUnlinkController extends AsyncNotifier<UnlinkRequest?> {
  @override
  Future<UnlinkRequest?> build() async {
    final user = ref.watch(currentUserProvider);
    final coupleId = ref.watch(
      coupleSessionProvider.select((s) => s.asData?.value.couple?.id),
    );
    final repo = ref.watch(unlinkRepositoryProvider);

    if (user == null || coupleId == null || repo == null) {
      return null;
    }

    final channel = repo.subscribeToUnlinkChanges(
      coupleId: coupleId,
      onRequestChanged: () {
        if (ref.mounted) unawaited(refresh());
      },
      onCoupleDeleted: () {
        if (ref.mounted) {
          unawaited(ref.read(coupleSessionProvider.notifier).refresh());
        }
      },
    );
    ref.onDispose(() async {
      try {
        await repo.unsubscribeChannel(channel);
      } catch (_) {
        // Best effort if the socket is already disconnected.
      }
    });
    return repo.fetchPendingRequest();
  }

  Future<void> refresh() async {
    final repo = ref.read(unlinkRepositoryProvider);
    final coupleId = ref.read(coupleSessionProvider).asData?.value.couple?.id;
    if (repo == null || coupleId == null) {
      state = const AsyncData(null);
      return;
    }
    state = await AsyncValue.guard(() => repo.fetchPendingRequest());
  }

  Future<UnlinkRequest> requestUnlink({
    required UnlinkReason reason,
    String? closingMessage,
  }) async {
    final repo = ref.read(unlinkRepositoryProvider);
    if (repo == null) {
      throw StateError('Supabase is not configured.');
    }
    final created = await repo.requestUnlink(
      reason: reason,
      closingMessage: closingMessage,
    );
    state = AsyncData(created);
    return created;
  }

  Future<void> cancelUnlink(String requestId) async {
    final repo = ref.read(unlinkRepositoryProvider);
    if (repo == null) {
      throw StateError('Supabase is not configured.');
    }
    await repo.cancelUnlink(requestId);
    state = const AsyncData(null);
  }

  Future<void> confirmUnlink(String requestId) async {
    final repo = ref.read(unlinkRepositoryProvider);
    if (repo == null) {
      throw StateError('Supabase is not configured.');
    }
    final closed = await repo.confirmUnlink(requestId);
    if (!ref.mounted) return;
    ref.read(coupleSessionProvider.notifier).completeUnlink(closed.coupleId);
  }
}

final pendingUnlinkProvider =
    AsyncNotifierProvider<PendingUnlinkController, UnlinkRequest?>(
      PendingUnlinkController.new,
    );
