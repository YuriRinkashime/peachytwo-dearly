import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/storage/dearly_media_service.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';

final chatCurrentUserIdProvider = Provider<String?>((ref) {
  final session = ref.watch(coupleSessionProvider).asData?.value;
  return session?.profile?.id ?? ref.watch(currentUserProvider)?.id;
});

class CoupleMessagesController extends AsyncNotifier<List<CoupleMessage>> {
  @override
  Future<List<CoupleMessage>> build() async {
    final coupleId = ref.watch(activeCoupleIdProvider);
    final repo = ref.watch(chatRepositoryProvider);
    if (coupleId == null || repo == null) return const [];

    final channel = repo.subscribeToMessages(
      coupleId: coupleId,
      onEvent: _handleRealtime,
    );
    ref.onDispose(() {
      unawaited(repo.unsubscribeChannel(channel));
    });

    final messages = await repo.fetchMessages(coupleId);
    final media = ref.read(dearlyMediaServiceProvider);
    if (media != null) {
      await media.prefetchSignedUrls([
        for (final m in messages) m.photoPath,
        for (final m in messages) m.audioPath,
      ]);
    }
    return messages;
  }

  void _handleRealtime(PostgresChangePayload payload) {
    final current = state.asData?.value ?? const <CoupleMessage>[];
    if (payload.eventType == PostgresChangeEvent.delete) {
      final oldId = payload.oldRecord['id'] as String?;
      if (oldId == null) {
        unawaited(refresh());
        return;
      }
      state = AsyncData(current.where((m) => m.id != oldId).toList());
      return;
    }
    if (payload.newRecord.isNotEmpty) {
      final updated = CoupleMessage.fromJson(payload.newRecord);
      state = AsyncData(_mergeAndSort(current, updated));
    }
  }

  Future<void> refresh() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final repo = ref.read(chatRepositoryProvider);
    if (coupleId == null || repo == null) return;
    state = await AsyncValue.guard(() async {
      final messages = await repo.fetchMessages(coupleId);
      final media = ref.read(dearlyMediaServiceProvider);
      if (media != null) {
        await media.prefetchSignedUrls([
          for (final m in messages) m.photoPath,
          for (final m in messages) m.audioPath,
        ]);
      }
      return messages;
    });
  }

  Future<CoupleMessage> sendMessage({
    required String body,
    XFile? photoFile,
    String? replyToId,
    String? sharedPostId,
    String? quotedNoteText,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final userId = ref.read(chatCurrentUserIdProvider);
    final repo = ref.read(chatRepositoryProvider);
    if (coupleId == null || userId == null || repo == null) {
      throw StateError('Sign in and pair with your partner first.');
    }

    String? uploadedPath;
    final media = ref.read(dearlyMediaServiceProvider);
    if (photoFile != null) {
      if (media == null) {
        throw StateError('Photo uploads are unavailable right now.');
      }
      uploadedPath = await media.uploadChatPhoto(
        coupleId: coupleId,
        file: photoFile,
      );
    }

    try {
      final sent = await repo.sendMessage(
        coupleId: coupleId,
        senderId: userId,
        body: body,
        photoPath: uploadedPath,
        replyToId: replyToId,
        sharedPostId: sharedPostId,
        quotedNoteText: quotedNoteText,
      );
      final current = state.asData?.value ?? const <CoupleMessage>[];
      state = AsyncData(_mergeAndSort(current, sent));
      return sent;
    } catch (_) {
      if (uploadedPath != null && media != null) {
        unawaited(media.deleteObject(uploadedPath).catchError((_) {}));
      }
      rethrow;
    }
  }

  Future<CoupleMessage> sendVoiceNote({
    required Uint8List audioBytes,
    required int durationMs,
    String? replyToId,
  }) async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final userId = ref.read(chatCurrentUserIdProvider);
    final repo = ref.read(chatRepositoryProvider);
    final media = ref.read(dearlyMediaServiceProvider);
    if (coupleId == null || userId == null || repo == null || media == null) {
      throw StateError('Voice notes require a live connection and paired space.');
    }

    final uploadedPath = await media.uploadVoiceNote(
      coupleId: coupleId,
      bytes: audioBytes,
    );

    try {
      final sent = await repo.sendMessage(
        coupleId: coupleId,
        senderId: userId,
        body: '',
        audioPath: uploadedPath,
        audioDurationMs: ChatVoiceLogic.clampDurationMs(durationMs),
        replyToId: replyToId,
      );
      final current = state.asData?.value ?? const <CoupleMessage>[];
      state = AsyncData(_mergeAndSort(current, sent));
      return sent;
    } catch (_) {
      unawaited(media.deleteObject(uploadedPath).catchError((_) {}));
      rethrow;
    }
  }

  Future<void> markPartnerMessagesRead() async {
    final coupleId = ref.read(activeCoupleIdProvider);
    final myUserId = ref.read(chatCurrentUserIdProvider);
    final repo = ref.read(chatRepositoryProvider);
    if (coupleId == null || myUserId == null || repo == null) return;

    final current = state.asData?.value ?? const <CoupleMessage>[];
    final hasUnread = current.any(
      (m) => m.senderId != myUserId && m.readAt == null,
    );
    if (!hasUnread) return;

    final now = DateTime.now().toUtc();
    state = AsyncData([
      for (final m in current)
        if (m.senderId != myUserId && m.readAt == null)
          m.copyWith(readAt: now)
        else
          m,
    ]);

    try {
      await repo.markPartnerMessagesRead(
        coupleId: coupleId,
        myUserId: myUserId,
      );
    } catch (_) {
      // Best-effort read receipt sync; next fetch reconciles.
    }
  }

  Future<void> toggleReaction(CoupleMessage message, String emoji) async {
    final repo = ref.read(chatRepositoryProvider);
    if (repo == null) return;
    final nextEmoji = message.reactionEmoji == emoji ? null : emoji;
    final previous = state.asData?.value ?? const <CoupleMessage>[];
    final optimistic = nextEmoji == null
        ? message.copyWith(clearReaction: true)
        : message.copyWith(reactionEmoji: nextEmoji);
    state = AsyncData(_mergeAndSort(previous, optimistic));

    try {
      final saved = await repo.setReaction(
        messageId: message.id,
        emoji: nextEmoji,
      );
      final latest = state.asData?.value ?? previous;
      state = AsyncData(_mergeAndSort(latest, saved));
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  Future<void> deleteMessage(CoupleMessage message) async {
    final repo = ref.read(chatRepositoryProvider);
    if (repo == null) return;
    final previous = state.asData?.value ?? const <CoupleMessage>[];
    state = AsyncData(previous.where((m) => m.id != message.id).toList());
    try {
      await repo.deleteMessage(message.id);
      if (message.photoPath != null || message.audioPath != null) {
        final media = ref.read(dearlyMediaServiceProvider);
        if (message.photoPath != null) {
          unawaited(media?.deleteObject(message.photoPath!).catchError((_) {}));
        }
        if (message.audioPath != null) {
          unawaited(media?.deleteObject(message.audioPath!).catchError((_) {}));
        }
      }
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }
  }

  List<CoupleMessage> _mergeAndSort(
    List<CoupleMessage> list,
    CoupleMessage item,
  ) {
    final next = [
      item,
      for (final existing in list)
        if (existing.id != item.id) existing,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return next.length > 120 ? next.sublist(0, 120) : next;
  }
}

final coupleMessagesProvider =
    AsyncNotifierProvider<CoupleMessagesController, List<CoupleMessage>>(
      CoupleMessagesController.new,
    );

final unreadChatCountProvider = Provider<int>((ref) {
  final messages =
      ref.watch(coupleMessagesProvider).asData?.value ??
      const <CoupleMessage>[];
  final myUserId = ref.watch(chatCurrentUserIdProvider);
  return ChatMessageLogic.unreadCountForPartner(messages, myUserId);
});
