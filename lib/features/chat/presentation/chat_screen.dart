import 'dart:typed_data';
import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_models.dart';
import '../../../core/notifications/notification_providers.dart';
import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/storage/dearly_cached_image.dart';
import '../../../core/storage/dearly_media_service.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/reaction_burst.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/dearly_avatar.dart';
import '../../../core/widgets/photo_preview.dart';
import '../../../core/widgets/profile_preview_sheet.dart';
import '../../home/domain/dashboard_models.dart' show formatShortDate;
import '../../../core/widgets/pastel_card.dart';
import '../../doodle/domain/doodle_models.dart';
import '../../doodle/presentation/widgets/doodle_pad_sheet.dart';
import '../../memories/presentation/memories_providers.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../domain/chat_models.dart';
import 'chat_providers.dart';
import 'widgets/chat_wallpaper_layer.dart';
import 'widgets/voice_note_service.dart';

class CoupleChatScreen extends ConsumerStatefulWidget {
  const CoupleChatScreen({super.key});

  @override
  ConsumerState<CoupleChatScreen> createState() => _CoupleChatScreenState();
}

class _CoupleChatScreenState extends ConsumerState<CoupleChatScreen> {
  final _scroll = ScrollController();
  bool _showJump = false;

  void _trackPosition() {
    final away = _scroll.offset > 160;
    if (away != _showJump) setState(() => _showJump = away);
  }

  void _jumpToLatest() {
    if (!_scroll.hasClients) return;
    if (context.reduceMotion) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  final _inputController = TextEditingController();
  final _focusNode = FocusNode();
  final _voiceRecorder = ChatVoiceRecorder();
  final _voicePlayback = ChatVoicePlaybackController();
  CoupleMessage? _replyingTo;
  XFile? _pendingPhoto;
  Uint8List? _pendingPhotoBytes;
  bool _sending = false;
  bool _isRecording = false;
  bool _startingRecord = false;
  bool _holdToRecordActive = false;
  Duration _recordElapsed = Duration.zero;
  Timer? _recordTicker;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_trackPosition);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(coupleMessagesProvider.notifier).markPartnerMessagesRead(),
      );
      unawaited(
        ref
            .read(coupleNotificationsProvider.notifier)
            .markNotificationsReadByTypes(const [CoupleNotificationType.chat]),
      );
    });
  }

  @override
  void dispose() {
    _recordTicker?.cancel();
    unawaited(_voiceRecorder.dispose());
    _voicePlayback.dispose();
    _scroll.dispose();
    _inputController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickPhoto() async {
    final media = ref.read(dearlyMediaServiceProvider);
    if (media == null) {
      _showSnack('Photo updates need a live cloud connection.');
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Send a Photo Update',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_rounded),
                label: const Text('Choose from Gallery'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('Take a Photo'),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final file = await media.pickCompressedImage(source: source);
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pendingPhoto = file;
        _pendingPhotoBytes = bytes;
      });
    } catch (_) {
      _showSnack('Couldn’t load that photo.');
    }
  }

  Future<void> _openDoodlePad() async {
    final sent = await DoodlePadSheet.show(
      context,
      initialDestination: DoodleDestination.sendToChat,
      title: 'Draw for your partner 🎨',
    );
    if (sent == true && mounted) {
      _jumpToLatest();
      _showSnack('Doodle sent! 🎨💕');
    }
  }

  Future<void> _startVoiceRecording({bool holdMode = false}) async {
    if (_isRecording || _startingRecord || _sending) return;
    final media = ref.read(dearlyMediaServiceProvider);
    if (media == null) {
      _showSnack('Voice notes need a live cloud connection.');
      return;
    }
    setState(() {
      _startingRecord = true;
      _holdToRecordActive = holdMode;
    });
    await _voicePlayback.stop();
    final status = await _voiceRecorder.startRecording();
    if (!mounted) {
      if (status == VoiceRecordStartStatus.started) {
        unawaited(_voiceRecorder.cancel());
      }
      return;
    }
    setState(() => _startingRecord = false);

    switch (status) {
      case VoiceRecordStartStatus.started:
        context.impactFeedback();
        setState(() {
          _isRecording = true;
          _recordElapsed = Duration.zero;
        });
        _recordTicker?.cancel();
        _recordTicker = Timer.periodic(const Duration(milliseconds: 200), (_) {
          if (!mounted || !_isRecording) return;
          final elapsed = _voiceRecorder.elapsed;
          if (elapsed.inSeconds >= ChatVoiceLogic.maxRecordingSeconds) {
            setState(
              () => _recordElapsed = const Duration(
                seconds: ChatVoiceLogic.maxRecordingSeconds,
              ),
            );
            unawaited(_finishAndSendVoiceRecording());
          } else {
            setState(() => _recordElapsed = elapsed);
          }
        });
      case VoiceRecordStartStatus.permissionDenied:
        _holdToRecordActive = false;
        _showSnack(
          'Microphone permission is needed to record voice notes. You can allow it in Android settings.',
        );
      case VoiceRecordStartStatus.unsupported:
        _holdToRecordActive = false;
        _showSnack('Voice notes are available on Android devices.');
      case VoiceRecordStartStatus.error:
        _holdToRecordActive = false;
        _showSnack('Couldn’t start microphone recording right now.');
    }
  }

  Future<void> _cancelVoiceRecording() async {
    _recordTicker?.cancel();
    _recordTicker = null;
    _holdToRecordActive = false;
    await _voiceRecorder.cancel();
    if (!mounted) return;
    setState(() {
      _isRecording = false;
      _recordElapsed = Duration.zero;
    });
  }

  Future<void> _finishAndSendVoiceRecording() async {
    if (!_isRecording || _sending) return;
    _recordTicker?.cancel();
    _recordTicker = null;
    _holdToRecordActive = false;
    setState(() {
      _isRecording = false;
      _sending = true;
    });

    try {
      final clip = await _voiceRecorder.stopAndCapture();
      if (!mounted) return;
      if (clip == null) {
        _showSnack('Hold or record a little longer to send a voice note 🎙️');
        return;
      }
      context.impactFeedback();
      await ref
          .read(coupleMessagesProvider.notifier)
          .sendVoiceNote(
            audioBytes: clip.bytes,
            durationMs: clip.durationMs,
            replyToId: _replyingTo?.id,
          );
      if (!mounted) return;
      _jumpToLatest();
      setState(() {
        _replyingTo = null;
        _recordElapsed = Duration.zero;
      });
    } catch (e) {
      _showSnack(
        e is StateError
            ? e.message
            : 'Couldn’t send voice note right now. Try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _recordElapsed = Duration.zero;
        });
      }
    }
  }

  Future<void> _send() async {
    final body = _inputController.text.trim();
    if (!ChatMessageLogic.isValidDraft(
          body: body,
          photoPath: _pendingPhoto?.path,
        ) ||
        _sending) {
      return;
    }
    context.impactFeedback();
    setState(() => _sending = true);
    try {
      await ref
          .read(coupleMessagesProvider.notifier)
          .sendMessage(
            body: body,
            photoFile: _pendingPhoto,
            replyToId: _replyingTo?.id,
          );
      if (!mounted) return;
      _inputController.clear();
      _jumpToLatest();
      setState(() {
        _replyingTo = null;
        _pendingPhoto = null;
        _pendingPhotoBytes = null;
      });
    } catch (e) {
      _showSnack(
        e is StateError
            ? e.message
            : 'Couldn’t send message right now. Try again.',
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _startReply(CoupleMessage message) {
    context.selectionFeedback();
    setState(() => _replyingTo = message);
    _focusNode.requestFocus();
  }

  Future<void> _showMessageActions(
    CoupleMessage message, {
    required bool isMine,
  }) async {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    context.impactFeedback(strong: true);

    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isMine) ...[
                Text('React to message', style: text.titleMedium),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final emoji in CoupleMessage.quickReactions)
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          Navigator.of(context).pop();
                          unawaited(
                            ref
                                .read(coupleMessagesProvider.notifier)
                                .toggleReaction(message, emoji)
                                .catchError((_) {
                                  _showSnack('Couldn’t update reaction.');
                                }),
                          );
                        },
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: message.reactionEmoji == emoji
                                ? palette.selectionGlow
                                : palette.surfaceSoft,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: message.reactionEmoji == emoji
                                  ? palette.primaryDeep
                                  : palette.cardBorder,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 21),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: Icon(Icons.reply_rounded, color: palette.emphasis),
                title: const Text('Reply'),
                onTap: () {
                  Navigator.of(context).pop();
                  _startReply(message);
                },
              ),
              if (isMine)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: const Text('Delete message'),
                  onTap: () {
                    Navigator.of(context).pop();
                    unawaited(
                      ref
                          .read(coupleMessagesProvider.notifier)
                          .deleteMessage(message)
                          .catchError((_) {
                            _showSnack('Couldn’t delete message right now.');
                          }),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final myUserId = ref.watch(chatCurrentUserIdProvider);
    final messagesAsync = ref.watch(coupleMessagesProvider);

    ref.listen<AsyncValue<List<CoupleNotification>>>(
      coupleNotificationsProvider,
      (_, next) {
        final items = next.asData?.value;
        if (items != null &&
            items.any(
              (n) => n.type == CoupleNotificationType.chat && !n.isRead,
            )) {
          unawaited(
            ref
                .read(coupleNotificationsProvider.notifier)
                .markNotificationsReadByTypes(const [
                  CoupleNotificationType.chat,
                ]),
          );
        }
      },
    );

    ref.listen<AsyncValue<List<CoupleMessage>>>(coupleMessagesProvider, (
      _,
      next,
    ) {
      final list = next.asData?.value;
      if (list != null &&
          myUserId != null &&
          list.any((m) => m.senderId != myUserId && m.readAt == null)) {
        unawaited(
          ref.read(coupleMessagesProvider.notifier).markPartnerMessagesRead(),
        );
        unawaited(
          ref
              .read(coupleNotificationsProvider.notifier)
              .markNotificationsReadByTypes(const [
                CoupleNotificationType.chat,
              ]),
        );
      }
    });

    final partner = session?.partnerProfile;
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'Your Partner';
    final partnerPreview = partner == null
        ? null
        : ProfilePreviewData.fromUserProfile(
            partner,
            isSelf: false,
            isPartner: true,
          );
    final messages = messagesAsync.asData?.value ?? const <CoupleMessage>[];
    final today = DateTime.now();
    final lastSeen = messages
        .where((m) => m.isSentBy(myUserId) && m.isRead)
        .firstOrNull;
    final byId = {for (final m in messages) m.id: m};
    final wallpaper = ref.watch(chatWallpaperProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    // Let Android's animated IME insets resize the reversed list once.
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        actions: [
          IconButton(
            key: const ValueKey('chat-wallpaper-button'),
            tooltip: 'Chat wallpaper',
            icon: const Icon(Icons.wallpaper_rounded),
            onPressed: () {
              context.selectionFeedback();
              ChatWallpaperPickerSheet.show(context);
            },
          ),
        ],
        title: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: partnerPreview == null
              ? null
              : () {
                  context.selectionFeedback();
                  ProfilePreviewSheet.show(
                    context,
                    data: partnerPreview,
                    onOpenChat: () {},
                  );
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              children: [
                DearlyAvatar(
                  avatarUrl: partner?.avatarUrl,
                  size: 38,
                  profilePreview: partnerPreview,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        partnerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium,
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.lock_rounded,
                            size: 11,
                            color: palette.emphasis,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Private · Just the two of you',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: DearlyBackground(
        child: Stack(
          fit: StackFit.expand,
          children: [
            ChatWallpaperLayer(
              key: ValueKey('chat-wallpaper-layer-${wallpaper.storageValue}'),
              style: wallpaper,
            ),
            SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  children: [
                    Expanded(
                      child: messagesAsync.isLoading && messages.isEmpty
                          ? Center(
                              child: Text(
                                'Loading messages…',
                                style: text.bodyMedium,
                              ),
                            )
                          : messages.isEmpty
                          ? Center(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(24),
                                child: PastelCard(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        '💌',
                                        style: TextStyle(fontSize: 36),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        'Say hi to $partnerName',
                                        style: text.titleLarge,
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Your cozy private chat with photo updates, replies, and sweet reactions.',
                                        style: text.bodyMedium,
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : Stack(
                              fit: StackFit.expand,
                              children: [
                                ListView.builder(
                                  controller: _scroll,
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  reverse: true,
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    12,
                                    16,
                                    12,
                                  ),
                                  itemCount: messages.length,
                                  itemBuilder: (context, index) {
                                    final message = messages[index];
                                    final isMine = message.isSentBy(myUserId);
                                    final replyTarget =
                                        ChatMessageLogic.resolveReplyTarget(
                                          message,
                                          byId,
                                        );
                                    // Index zero is the newest message in this reversed list.
                                    final local = message.createdAt.toLocal();
                                    final startsDay =
                                        index + 1 == messages.length ||
                                        !DateUtils.isSameDay(
                                          local,
                                          messages[index + 1].createdAt
                                              .toLocal(),
                                        );
                                    return Column(
                                      key: ValueKey(message.id),
                                      children: [
                                        if (startsDay)
                                          _ChatDateDivider(
                                            day: local,
                                            today: today,
                                          ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          child: Dismissible(
                                            key: ValueKey(
                                              'swipe-${message.id}',
                                            ),
                                            direction:
                                                DismissDirection.startToEnd,
                                            dismissThresholds: const {
                                              DismissDirection.startToEnd: 0.18,
                                            },
                                            confirmDismiss: (_) async {
                                              _startReply(message);
                                              return false;
                                            },
                                            background: Align(
                                              alignment: Alignment.centerLeft,
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 16,
                                                ),
                                                child: Icon(
                                                  Icons.reply_rounded,
                                                  color: palette.emphasis,
                                                ),
                                              ),
                                            ),
                                            child: _ChatMessageBubble(
                                              message: message,
                                              isMine: isMine,
                                              partnerName: partnerName,
                                              replyTarget: replyTarget,
                                              replyAuthorLabel:
                                                  replyTarget == null
                                                  ? null
                                                  : replyTarget.isSentBy(
                                                      myUserId,
                                                    )
                                                  ? 'You'
                                                  : partnerName,
                                              showSeen: message == lastSeen,
                                              voicePlayback: _voicePlayback,
                                              defaultReactionEmoji: ref.watch(
                                                defaultReactionEmojiProvider,
                                              ),
                                              onDoubleTapReact: !isMine
                                                  ? () {
                                                      final emoji = ref.read(
                                                        defaultReactionEmojiProvider,
                                                      );
                                                      ref
                                                          .read(
                                                            devicePreferencesProvider
                                                                .notifier,
                                                          )
                                                          .hapticSelection();
                                                      unawaited(
                                                        ref
                                                            .read(
                                                              coupleMessagesProvider
                                                                  .notifier,
                                                            )
                                                            .toggleReaction(
                                                              message,
                                                              emoji,
                                                            )
                                                            .catchError((_) {
                                                              _showSnack(
                                                                'Couldn’t update reaction.',
                                                              );
                                                            }),
                                                      );
                                                    }
                                                  : null,
                                              onLongPress: () =>
                                                  _showMessageActions(
                                                    message,
                                                    isMine: isMine,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                if (_showJump)
                                  Positioned(
                                    right: 16,
                                    bottom: 12,
                                    child: CozyEntrance(
                                      child: CozyPressScale(
                                        child: PastelSurface(
                                          quality:
                                              context.dearlyGraphicsQuality,
                                          pill: true,
                                          child: IconButton(
                                            tooltip: 'Jump to latest',
                                            onPressed: _jumpToLatest,
                                            icon: Icon(
                                              Icons
                                                  .keyboard_double_arrow_down_rounded,
                                              color: palette.emphasis,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: constraints.maxHeight * .8,
                      ),
                      child: SingleChildScrollView(
                        primary: false,
                        reverse: true,
                        child: _ChatComposerBar(
                          controller: _inputController,
                          focusNode: _focusNode,
                          partnerName: partnerName,
                          replyingTo: _replyingTo,
                          replyAuthorLabel: _replyingTo == null
                              ? null
                              : _replyingTo!.isSentBy(myUserId)
                              ? 'You'
                              : partnerName,
                          pendingPhotoBytes: _pendingPhotoBytes,
                          sending: _sending,
                          isRecording: _isRecording,
                          startingRecord: _startingRecord,
                          recordElapsed: _recordElapsed,
                          onCancelReply: () =>
                              setState(() => _replyingTo = null),
                          onRemovePhoto: () => setState(() {
                            _pendingPhoto = null;
                            _pendingPhotoBytes = null;
                          }),
                          onPickPhoto: _pickPhoto,
                          onOpenDoodle: _openDoodlePad,
                          onStartRecording: () => _startVoiceRecording(),
                          onHoldStartRecording: () =>
                              _startVoiceRecording(holdMode: true),
                          onHoldEndRecording: () {
                            if (_holdToRecordActive && _isRecording) {
                              unawaited(_finishAndSendVoiceRecording());
                            }
                          },
                          onCancelRecording: _cancelVoiceRecording,
                          onSendRecording: _finishAndSendVoiceRecording,
                          onSend: _send,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatDateDivider extends StatelessWidget {
  const _ChatDateDivider({required this.day, required this.today});
  final DateTime day;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final label = DateUtils.isSameDay(day, today)
        ? 'Today'
        : DateUtils.isSameDay(day, yesterday)
        ? 'Yesterday'
        : formatShortDate(day);
    return Semantics(
      header: true,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: ShapeDecoration(
          color: palette.surfaceSoft,
          shape: StadiumBorder(side: BorderSide(color: palette.cardBorder)),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: palette.emphasis, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

/// Draw the curved tail and the rest of the bubble as a single outline.
class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.sent, this.fill, this.border);
  final bool sent;
  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const r = 21.0;
    canvas.save();
    if (sent) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    final path = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(17, h)
      ..quadraticBezierTo(10, h, 7, h - 3)
      ..cubicTo(1, h, -10, h + 1, -7, h - 2)
      ..quadraticBezierTo(0, h - 7, 0, h - 18)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.sent != sent || old.fill != fill || old.border != border;
}

class _ChatMessageBubble extends ConsumerStatefulWidget {
  const _ChatMessageBubble({
    required this.message,
    required this.isMine,
    required this.partnerName,
    required this.replyTarget,
    required this.replyAuthorLabel,
    required this.showSeen,
    required this.voicePlayback,
    required this.defaultReactionEmoji,
    this.onDoubleTapReact,
    required this.onLongPress,
  });

  final CoupleMessage message;
  final bool isMine;
  final String partnerName;
  final CoupleMessage? replyTarget;
  final String? replyAuthorLabel;
  final bool showSeen;
  final ChatVoicePlaybackController voicePlayback;
  final String defaultReactionEmoji;
  final VoidCallback? onDoubleTapReact;
  final VoidCallback onLongPress;

  @override
  ConsumerState<_ChatMessageBubble> createState() => _ChatMessageBubbleState();
}

class _ChatMessageBubbleState extends ConsumerState<_ChatMessageBubble> {
  final _burst = GlobalKey<ReactionBurstState>();

  void _handleDoubleTap() {
    final handler = widget.onDoubleTapReact;
    if (handler == null) return;
    _burst.currentState?.play();
    handler();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final isMine = widget.isMine;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final signedUrlAsync = message.hasPhoto
        ? ref.watch(signedMediaUrlProvider(message.photoPath))
        : const AsyncData<String?>(null);
    final signedUrl = signedUrlAsync.asData?.value;
    final audioUrlAsync = message.hasVoiceNote
        ? ref.watch(signedMediaUrlProvider(message.audioPath))
        : const AsyncData<String?>(null);
    final audioUrl = audioUrlAsync.asData?.value;

    final bubbleColor = isMine
        ? Color.alphaBlend(palette.selectionGlow, palette.surfaceSoft)
        : palette.cardSurface;
    final borderColor = isMine
        ? palette.primary.withValues(alpha: 0.45)
        : palette.cardBorder;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              key: ValueKey('chat-bubble-${message.id}'),
              onDoubleTap: widget.onDoubleTapReact != null
                  ? _handleDoubleTap
                  : null,
              onLongPress: widget.onLongPress,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: message.reactionEmoji != null ? 14 : 0,
                ),
                child: CustomPaint(
                  painter: _BubblePainter(isMine, bubbleColor, borderColor),
                  child: Padding(
                    padding: message.hasPhoto
                        ? const EdgeInsets.all(8)
                        : const EdgeInsets.fromLTRB(14, 10, 14, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.replyTarget != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: palette.background.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(12),
                              border: Border(
                                left: BorderSide(
                                  color: palette.primaryDeep,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.replyAuthorLabel ?? widget.partnerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.labelSmall?.copyWith(
                                    color: palette.emphasis,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  ChatMessageLogic.replyPreviewText(
                                    widget.replyTarget!,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodySmall?.copyWith(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (message.hasQuotedNote) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: palette.background.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(12),
                              border: Border(
                                left: BorderSide(
                                  color: palette.primary,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Replied to status note',
                                  style: text.labelSmall?.copyWith(
                                    color: palette.emphasis,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '“${message.quotedNoteText!}”',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodySmall?.copyWith(
                                    fontStyle: FontStyle.italic,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (message.hasSharedPost) ...[
                          _SharedPostChatCard(
                            postId: message.sharedPostId!,
                            onDoubleTap: widget.onDoubleTapReact != null
                                ? _handleDoubleTap
                                : null,
                          ),
                          if (message.hasBody ||
                              message.hasPhoto ||
                              message.hasVoiceNote)
                            const SizedBox(height: 8),
                        ],
                        if (message.hasPhoto) ...[
                          Container(
                            width: 250,
                            height: 188,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: palette.surfaceSoft,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: signedUrl != null
                                ? PhotoPreview(
                                    tag: 'chat-${message.id}',
                                    url: signedUrl,
                                    storagePath: message.photoPath,
                                    onDoubleTap: widget.onDoubleTapReact != null
                                        ? _handleDoubleTap
                                        : null,
                                  )
                                : Icon(
                                    signedUrlAsync.isLoading
                                        ? Icons.photo_outlined
                                        : Icons.broken_image_outlined,
                                    color: palette.textSecondary,
                                  ),
                          ),
                          if (message.hasBody || message.hasVoiceNote)
                            const SizedBox(height: 8),
                        ],
                        if (message.hasVoiceNote) ...[
                          VoiceNoteBubble(
                            message: message,
                            signedUrl: audioUrl,
                            isResolvingUrl: audioUrlAsync.isLoading,
                            playback: widget.voicePlayback,
                            isMine: isMine,
                          ),
                          if (message.hasBody) const SizedBox(height: 8),
                        ],
                        if (message.hasBody)
                          Text(
                            message.body,
                            style: text.bodyMedium?.copyWith(
                              color: palette.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatClockTime(message.createdAt.toLocal()),
                              style: text.bodySmall?.copyWith(fontSize: 10.5),
                            ),
                            if (isMine) ...[
                              const SizedBox(width: 5),
                              Icon(
                                message.isRead
                                    ? Icons.done_all_rounded
                                    : Icons.done_rounded,
                                size: 14,
                                color: message.isRead
                                    ? palette.emphasis
                                    : palette.textSecondary,
                              ),
                              if (widget.showSeen) ...[
                                const SizedBox(width: 3),
                                Text(
                                  'Seen',
                                  style: text.labelSmall?.copyWith(
                                    fontSize: 12,
                                    color: palette.emphasis,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (widget.onDoubleTapReact != null)
              Positioned.fill(
                child: ReactionBurst(
                  key: _burst,
                  emoji: widget.defaultReactionEmoji,
                ),
              ),
            if (message.reactionEmoji != null)
              Positioned(
                bottom: 0,
                right: isMine ? 10 : null,
                left: isMine ? null : 10,
                child: GestureDetector(
                  key: ValueKey('chat-reaction-pill-${message.id}'),
                  onTap: widget.onLongPress,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: palette.cardSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: palette.cardBorder),
                    ),
                    child: Text(
                      message.reactionEmoji!,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChatComposerBar extends StatelessWidget {
  const _ChatComposerBar({
    required this.controller,
    required this.focusNode,
    required this.partnerName,
    required this.replyingTo,
    required this.replyAuthorLabel,
    required this.pendingPhotoBytes,
    required this.sending,
    required this.isRecording,
    required this.startingRecord,
    required this.recordElapsed,
    required this.onCancelReply,
    required this.onRemovePhoto,
    required this.onPickPhoto,
    required this.onOpenDoodle,
    required this.onStartRecording,
    required this.onHoldStartRecording,
    required this.onHoldEndRecording,
    required this.onCancelRecording,
    required this.onSendRecording,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String partnerName;
  final CoupleMessage? replyingTo;
  final String? replyAuthorLabel;
  final Uint8List? pendingPhotoBytes;
  final bool sending;
  final bool isRecording;
  final bool startingRecord;
  final Duration recordElapsed;
  final VoidCallback onCancelReply;
  final VoidCallback onRemovePhoto;
  final VoidCallback onPickPhoto;
  final VoidCallback onOpenDoodle;
  final VoidCallback onStartRecording;
  final VoidCallback onHoldStartRecording;
  final VoidCallback onHoldEndRecording;
  final VoidCallback onCancelRecording;
  final VoidCallback onSendRecording;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final frost =
        !context.reduceMotion &&
        context.dearlyGraphicsQuality.enableSparklesAndGlow;
    final composer = Container(
      decoration: BoxDecoration(
        color: frost
            ? palette.cardSurface.withValues(alpha: .82)
            : palette.cardSurface,
        border: Border(top: BorderSide(color: palette.cardBorder, width: 1.1)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (replyingTo != null)
            Container(
              color: palette.surfaceSoft,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.reply_rounded, size: 16, color: palette.emphasis),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Replying to ${replyAuthorLabel ?? partnerName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          ChatMessageLogic.replyPreviewText(replyingTo!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: onCancelReply,
                  ),
                ],
              ),
            ),
          if (pendingPhotoBytes != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        pendingPhotoBytes!,
                        width: 74,
                        height: 74,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: -6,
                      right: -6,
                      child: Material(
                        color: palette.cardSurface,
                        shape: CircleBorder(
                          side: BorderSide(color: palette.cardBorder),
                        ),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onRemovePhoto,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.close_rounded, size: 14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final showMic =
                    !isRecording &&
                    value.text.trim().isEmpty &&
                    pendingPhotoBytes == null;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (isRecording) ...[
                      IconButton(
                        tooltip: 'Cancel voice note',
                        onPressed: sending ? null : onCancelRecording,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: palette.surfaceSoft,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: palette.primary.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: palette.primaryDeep,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Recording voice note…',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.labelLarge?.copyWith(
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '${ChatVoiceLogic.formatDuration(recordElapsed)} / 1:00',
                                style: text.labelMedium?.copyWith(
                                  color: palette.emphasis,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      IconButton(
                        tooltip: 'Attach photo',
                        onPressed: sending ? null : onPickPhoto,
                        icon: Icon(
                          Icons.add_photo_alternate_rounded,
                          color: palette.emphasis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Draw a doodle',
                        onPressed: sending ? null : onOpenDoodle,
                        icon: Icon(
                          Icons.brush_rounded,
                          color: palette.emphasis,
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          readOnly: sending,
                          controller: controller,
                          focusNode: focusNode,
                          maxLines: 4,
                          minLines: 1,
                          maxLength: CoupleMessage.maxBodyLength,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'Message $partnerName…',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    GestureDetector(
                      onLongPressStart: showMic && !sending && !startingRecord
                          ? (_) => onHoldStartRecording()
                          : null,
                      onLongPressEnd: (_) => onHoldEndRecording(),
                      child: CozyPressScale(
                        enabled: !sending && !startingRecord,
                        child: isRecording
                            ? FilledButton(
                                key: const ValueKey('voice-send-button'),
                                onPressed: sending ? null : onSendRecording,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                                child: const Icon(Icons.send_rounded, size: 20),
                              )
                            : showMic
                            ? Tooltip(
                                message: 'Tap or hold to record voice note',
                                child: FilledButton(
                                  key: const ValueKey('voice-mic-button'),
                                  onPressed: sending || startingRecord
                                      ? null
                                      : onStartRecording,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                  ),
                                  child: startingRecord || sending
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: Icon(
                                            Icons.more_horiz_rounded,
                                            size: 18,
                                          ),
                                        )
                                      : const Icon(Icons.mic_rounded, size: 21),
                                ),
                              )
                            : FilledButton(
                                onPressed: sending ? null : onSend,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                                child: sending
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: Icon(
                                          Icons.more_horiz_rounded,
                                          size: 18,
                                        ),
                                      )
                                    : const Icon(Icons.send_rounded, size: 20),
                              ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        if (frost)
          Positioned.fill(
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        composer,
      ],
    );
  }
}

String _formatClockTime(DateTime localTime) {
  final hour = localTime.hour % 12 == 0 ? 12 : localTime.hour % 12;
  final minute = localTime.minute.toString().padLeft(2, '0');
  final suffix = localTime.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $suffix';
}

class _SharedPostChatCard extends ConsumerWidget {
  const _SharedPostChatCard({required this.postId, this.onDoubleTap});

  final String postId;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final feed =
        ref.watch(memoriesProvider).asData?.value ?? const MemoriesFeedState();
    final post = feed.posts.where((p) => p.id == postId).firstOrNull;
    final author = post == null ? null : feed.authorsById[post.authorId];
    final thumbAsync = (post != null && post.hasPhoto)
        ? ref.watch(signedMediaUrlProvider(post.photoPath))
        : const AsyncData<String?>(null);
    final thumbUrl = thumbAsync.asData?.value;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onDoubleTap: onDoubleTap,
      onTap: () {
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          router.push('/community?postId=$postId');
        }
      },
      child: Container(
        width: 252,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.cardSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.public_rounded, size: 14, color: palette.emphasis),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    post != null
                        ? '${author?.displayName ?? 'Community'} · ${post.category.chipLabel}'
                        : 'Shared Community Post',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            if (thumbUrl != null) ...[
              const SizedBox(height: 8),
              DearlyCachedImage(
                imageUrl: thumbUrl,
                storagePath: post?.photoPath,
                height: 110,
                width: double.infinity,
                fit: BoxFit.cover,
                memCacheWidth: DearlyCachedImage.thumbnailMemCacheWidth,
                borderRadius: BorderRadius.circular(10),
                errorWidget: const SizedBox.shrink(),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              post != null && post.caption.trim().isNotEmpty
                  ? post.caption.trim()
                  : 'Shared Community Post',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium?.copyWith(color: palette.textPrimary),
            ),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'View in Community',
                    style: text.labelMedium?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: palette.emphasis,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
