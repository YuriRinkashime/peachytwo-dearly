import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/storage/dearly_media_service.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../data/doodle_repository.dart';
import '../domain/doodle_models.dart';

class CoupleDoodlesController extends AsyncNotifier<List<CoupleDoodle>> {
  @override
  Future<List<CoupleDoodle>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(doodleRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToDoodles(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    final doodles = await repo.fetchDoodles(coupleId);
    final media = ref.read(dearlyMediaServiceProvider);
    if (media != null) {
      unawaited(media.prefetchSignedUrls(doodles.map((d) => d.imagePath)));
    }
    return doodles;
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <CoupleDoodle>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId != null) {
        state = AsyncData(current.where((d) => d.id != oldId).toList());
      } else {
        unawaited(refresh());
      }
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      final doodle = CoupleDoodle.fromJson(payload.newRecord);
      state = AsyncData(_upsert(current, doodle));
      unawaited(
        ref.read(dearlyMediaServiceProvider)?.prefetchSignedUrls([
              doodle.imagePath,
            ]),
      );
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(doodleRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() async {
      final doodles = await repo.fetchDoodles(coupleId);
      final media = ref.read(dearlyMediaServiceProvider);
      if (media != null) {
        unawaited(media.prefetchSignedUrls(doodles.map((d) => d.imagePath)));
      }
      return doodles;
    });
  }

  Future<CoupleDoodle> publishDoodle({
    required Uint8List pngBytes,
    String caption = '',
    required DoodleDestination destination,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(doodleRepositoryProvider);
    final media = ref.read(dearlyMediaServiceProvider);
    if (coupleId == null || repo == null || media == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    final uploadedPath = await media.uploadDoodlePng(
      coupleId: coupleId,
      bytes: pngBytes,
    );

    try {
      final result = await repo.publishDoodle(
        imagePath: uploadedPath,
        caption: caption,
        pinToHome: destination.shouldPinToHome,
        sendToChat: destination.shouldSendToChat,
      );
      final current = state.asData?.value ?? const <CoupleDoodle>[];
      final normalized = destination.shouldPinToHome
          ? [for (final d in current) d.copyWith(pinnedToHome: false)]
          : current;
      state = AsyncData(_upsert(normalized, result.doodle));
      unawaited(media.prefetchSignedUrls([uploadedPath]));
      if (destination.shouldSendToChat) {
        unawaited(ref.read(coupleMessagesProvider.notifier).refresh());
      }
      return result.doodle;
    } catch (_) {
      unawaited(media.deleteObject(uploadedPath).catchError((_) {}));
      rethrow;
    }
  }

  Future<CoupleDoodle?> toggleReaction(
    CoupleDoodle doodle,
    String emoji,
  ) async {
    final repo = ref.read(doodleRepositoryProvider);
    final nextReaction = doodle.partnerReaction == emoji ? null : emoji;
    final previous = state.asData?.value ?? const <CoupleDoodle>[];
    final optimistic = nextReaction == null
        ? doodle.copyWith(clearPartnerReaction: true)
        : doodle.copyWith(partnerReaction: nextReaction);
    state = AsyncData(_upsert(previous, optimistic));

    if (repo == null) return optimistic;
    try {
      final saved = await repo.reactToDoodle(
        doodleId: doodle.id,
        reaction: nextReaction,
      );
      final latest = state.asData?.value ?? previous;
      state = AsyncData(_upsert(latest, saved));
      return saved;
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<CoupleDoodle> _upsert(List<CoupleDoodle> list, CoupleDoodle item) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next.length > 25 ? next.sublist(0, 25) : next;
  }
}

final coupleDoodlesProvider =
    AsyncNotifierProvider<CoupleDoodlesController, List<CoupleDoodle>>(
      CoupleDoodlesController.new,
    );

/// Resolves the doodle to showcase on the Home dashboard: prefers the pinned
/// doodle, otherwise falls back to the latest drawing.
final latestHomeDoodleProvider = Provider<CoupleDoodle?>((ref) {
  final doodles =
      ref.watch(coupleDoodlesProvider).asData?.value ?? const <CoupleDoodle>[];
  if (doodles.isEmpty) return null;
  for (final d in doodles) {
    if (d.pinnedToHome) return d;
  }
  return doodles.first;
});
