import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../domain/chat_models.dart';

enum VoiceRecordStartStatus { started, permissionDenied, unsupported, error }

@immutable
class RecordedVoiceClip {
  const RecordedVoiceClip({required this.bytes, required this.durationMs});

  final Uint8List bytes;
  final int durationMs;
}

/// Safe, Android-guarded AAC voice note recorder.
///
/// Never instantiates native audio plugins or requests microphone permission
/// until [startRecording] is explicitly called by the user. Safely no-ops in
/// widget tests and non-Android runtimes.
class ChatVoiceRecorder {
  ChatVoiceRecorder({this.supportedOverride});

  final bool? supportedOverride;
  AudioRecorder? _recorder;
  String? _activeFilePath;
  DateTime? _startedAt;
  bool _recording = false;

  bool get isSupported =>
      supportedOverride ?? ChatVoiceLogic.isAudioRuntimeSupported();

  bool get isRecording => _recording;

  Duration get elapsed {
    final start = _startedAt;
    if (!_recording || start == null) return Duration.zero;
    final diff = DateTime.now().difference(start);
    return diff.isNegative ? Duration.zero : diff;
  }

  Future<VoiceRecordStartStatus> startRecording() async {
    if (!isSupported) return VoiceRecordStartStatus.unsupported;
    if (_recording) return VoiceRecordStartStatus.started;

    try {
      final recorder = _recorder ??= AudioRecorder();
      final granted = await recorder.hasPermission(request: true);
      if (!granted) {
        return VoiceRecordStartStatus.permissionDenied;
      }

      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
      final outPath =
          '${tempDir.path}${Platform.pathSeparator}dearly_vn_$ts.m4a';

      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: ChatVoiceLogic.encodeBitRate,
          sampleRate: ChatVoiceLogic.encodeSampleRate,
          numChannels: 1,
        ),
        path: outPath,
      );
      _activeFilePath = outPath;
      _startedAt = DateTime.now();
      _recording = true;
      return VoiceRecordStartStatus.started;
    } on MissingPluginException {
      return VoiceRecordStartStatus.unsupported;
    } catch (_) {
      await _cleanupTempFile();
      _recording = false;
      _startedAt = null;
      return VoiceRecordStartStatus.error;
    }
  }

  /// Stops recording and reads the encoded `.m4a` bytes.
  /// Returns `null` if recording was shorter than [CoupleMessage.minVoiceDurationMs]
  /// or no audio file was captured.
  Future<RecordedVoiceClip?> stopAndCapture() async {
    if (!_recording) return null;
    final elapsedMs = elapsed.inMilliseconds;
    _recording = false;
    _startedAt = null;

    String? recordedPath = _activeFilePath;
    try {
      final stoppedPath = await _recorder?.stop();
      if (stoppedPath != null && stoppedPath.isNotEmpty) {
        recordedPath = stoppedPath;
      }
    } catch (_) {
      await _cleanupTempFile(recordedPath);
      return null;
    }

    try {
      if (elapsedMs < CoupleMessage.minVoiceDurationMs ||
          recordedPath == null ||
          recordedPath.isEmpty) {
        await _cleanupTempFile(recordedPath);
        return null;
      }
      final file = File(recordedPath);
      if (!await file.exists()) {
        return null;
      }
      final bytes = await file.readAsBytes();
      await _cleanupTempFile(recordedPath);
      if (bytes.isEmpty) return null;
      return RecordedVoiceClip(
        bytes: bytes,
        durationMs: ChatVoiceLogic.clampDurationMs(elapsedMs),
      );
    } catch (_) {
      await _cleanupTempFile(recordedPath);
      return null;
    }
  }

  Future<void> cancel() async {
    final path = _activeFilePath;
    _recording = false;
    _startedAt = null;
    _activeFilePath = null;
    try {
      await _recorder?.cancel();
    } catch (_) {
      // Ignore cancel errors if recorder wasn't active.
    }
    await _cleanupTempFile(path);
  }

  Future<void> dispose() async {
    final path = _activeFilePath;
    _recording = false;
    _startedAt = null;
    _activeFilePath = null;
    final recorder = _recorder;
    _recorder = null;
    if (recorder != null) {
      try {
        await recorder.dispose();
      } catch (_) {
        // Safe cleanup on screen exit.
      }
    }
    await _cleanupTempFile(path);
  }

  Future<void> _cleanupTempFile([String? path]) async {
    final target = path ?? _activeFilePath;
    if (path == null || path == _activeFilePath) {
      _activeFilePath = null;
    }
    if (target == null || target.isEmpty) return;
    try {
      final file = File(target);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort temp cleanup.
    }
  }
}

/// Manages single-active-track voice note playback for [CoupleChatScreen].
///
/// Safe no-op outside Android runtime / in widget tests and disposes cleanly
/// on screen exit.
class ChatVoicePlaybackController extends ChangeNotifier {
  ChatVoicePlaybackController({this.supportedOverride});

  final bool? supportedOverride;
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _completeSub;

  String? _activeMessageId;
  String? _activeUrl;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _disposed = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  bool get isSupported =>
      supportedOverride ?? ChatVoiceLogic.isAudioRuntimeSupported();

  String? get activeMessageId => _activeMessageId;
  bool get isPlaying => _isPlaying;
  bool get isLoading => _isLoading;
  Duration get position => _position;
  Duration get duration => _duration;

  bool isActive(String messageId) => _activeMessageId == messageId;
  bool isPlayingMessage(String messageId) =>
      _activeMessageId == messageId && _isPlaying;
  bool isLoadingMessage(String messageId) =>
      _activeMessageId == messageId && _isLoading;

  Duration positionFor(String messageId) =>
      _activeMessageId == messageId ? _position : Duration.zero;

  Duration durationFor(String messageId, {int? fallbackDurationMs}) {
    if (_activeMessageId == messageId && _duration > Duration.zero) {
      return _duration;
    }
    return Duration(milliseconds: (fallbackDurationMs ?? 0).clamp(0, 65000));
  }

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;

    final player = AudioPlayer();
    _player = player;

    _stateSub = player.onPlayerStateChanged.listen((state) {
      if (_disposed) return;
      _isPlaying = state == PlayerState.playing;
      if (state == PlayerState.playing ||
          state == PlayerState.paused ||
          state == PlayerState.stopped ||
          state == PlayerState.completed) {
        _isLoading = false;
      }
      notifyListeners();
    });
    _posSub = player.onPositionChanged.listen((pos) {
      if (_disposed) return;
      _position = pos;
      notifyListeners();
    });
    _durSub = player.onDurationChanged.listen((dur) {
      if (_disposed) return;
      if (dur > Duration.zero) {
        _duration = dur;
        notifyListeners();
      }
    });
    _completeSub = player.onPlayerComplete.listen((_) {
      if (_disposed) return;
      _isPlaying = false;
      _isLoading = false;
      _position = Duration.zero;
      notifyListeners();
    });

    return player;
  }

  Future<void> togglePlayPause({
    required String messageId,
    required String url,
    int? knownDurationMs,
  }) async {
    if (_disposed || !isSupported || url.trim().isEmpty) return;

    try {
      final player = _ensurePlayer();
      if (_activeMessageId == messageId && _activeUrl == url) {
        if (_isPlaying) {
          await player.pause();
        } else {
          if (_position >= _duration && _duration > Duration.zero) {
            await player.seek(Duration.zero);
          }
          await player.resume();
        }
        return;
      }

      _activeMessageId = messageId;
      _activeUrl = url;
      _position = Duration.zero;
      _duration = Duration(
        milliseconds: (knownDurationMs ?? 0).clamp(0, 65000),
      );
      _isLoading = true;
      _isPlaying = false;
      notifyListeners();

      await player.stop();
      await player.play(UrlSource(url));
    } on MissingPluginException {
      _isLoading = false;
      _isPlaying = false;
      notifyListeners();
    } catch (_) {
      _isLoading = false;
      _isPlaying = false;
      notifyListeners();
    }
  }

  Future<void> seek(String messageId, Duration target) async {
    if (_disposed || !isSupported || _activeMessageId != messageId) return;
    final player = _player;
    if (player == null) return;
    try {
      _position = target;
      notifyListeners();
      await player.seek(target);
    } catch (_) {
      // Non-fatal seek error.
    }
  }

  Future<void> stop() async {
    if (_disposed) return;
    _isPlaying = false;
    _isLoading = false;
    _position = Duration.zero;
    notifyListeners();
    try {
      await _player?.stop();
    } catch (_) {
      // Safe stop.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_stateSub?.cancel());
    unawaited(_posSub?.cancel());
    unawaited(_durSub?.cancel());
    unawaited(_completeSub?.cancel());
    final player = _player;
    _player = null;
    if (player != null) {
      unawaited(player.dispose().catchError((_) {}));
    }
    super.dispose();
  }
}

/// Inline playable pastel Voice Note bubble for Private Chat.
class VoiceNoteBubble extends StatelessWidget {
  const VoiceNoteBubble({
    super.key,
    required this.message,
    required this.signedUrl,
    required this.isResolvingUrl,
    required this.playback,
    required this.isMine,
  });

  final CoupleMessage message;
  final String? signedUrl;
  final bool isResolvingUrl;
  final ChatVoicePlaybackController playback;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: playback,
      builder: (context, _) {
        final isActive = playback.isActive(message.id);
        final isPlaying = playback.isPlayingMessage(message.id);
        final isLoading =
            isResolvingUrl || playback.isLoadingMessage(message.id);
        final totalDuration = playback.durationFor(
          message.id,
          fallbackDurationMs: message.audioDurationMs,
        );
        final currentPos = playback.positionFor(message.id);
        final maxMs = totalDuration.inMilliseconds > 0
            ? totalDuration.inMilliseconds.toDouble()
            : 1.0;
        final clampedMs = currentPos.inMilliseconds
            .clamp(
              0,
              totalDuration.inMilliseconds > 0
                  ? totalDuration.inMilliseconds
                  : 0,
            )
            .toDouble();

        final durationLabel = isActive && currentPos > Duration.zero
            ? '${ChatVoiceLogic.formatDuration(currentPos)} / ${ChatVoiceLogic.formatDurationMs(totalDuration.inMilliseconds)}'
            : message.formattedVoiceDuration;

        final canPlay = signedUrl != null && signedUrl!.isNotEmpty;

        final ink = isMine ? palette.emphasis : palette.primaryDeep;
        return RepaintBoundary(
          child: SizedBox(
            width: 236,
            child: Row(
              children: [
                CozyPressScale(
                  enabled: canPlay && !isLoading,
                  child: Material(
                    color: isMine ? palette.cardSurface : palette.surfaceSoft,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: canPlay && !isLoading
                          ? () {
                              context.selectionFeedback();
                              playback.togglePlayPause(
                                messageId: message.id,
                                url: signedUrl!,
                                knownDurationMs: message.audioDurationMs,
                              );
                            }
                          : null,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: isLoading
                              ? Icon(
                                  Icons.hourglass_top_rounded,
                                  semanticLabel: 'Loading voice note',
                                  color: ink,
                                  size: 20,
                                )
                              : Icon(
                                  isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  semanticLabel: isPlaying
                                      ? 'Pause voice note'
                                      : 'Play voice note',
                                  color: ink,
                                  size: 28,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 48,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: _VoiceWave(
                                progress: clampedMs / maxMs,
                                ink: ink,
                              ),
                            ),
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 0,
                                trackGap: 0,
                                thumbColor: ink,
                                disabledThumbColor: Colors.transparent,
                                overlayColor: Colors.transparent,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                  elevation: 0,
                                  pressedElevation: 0,
                                ),
                                overlayShape: SliderComponentShape.noOverlay,
                              ),
                              child: Slider(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                value: clampedMs,
                                min: 0,
                                max: maxMs,
                                semanticFormatterCallback: (value) =>
                                    ChatVoiceLogic.formatDurationMs(
                                      value.round(),
                                    ),
                                onChanged:
                                    isActive && totalDuration > Duration.zero
                                    ? (val) => playback.seek(
                                        message.id,
                                        Duration(milliseconds: val.round()),
                                      )
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.mic_rounded,
                              size: 12,
                              color: palette.emphasis,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Voice note',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.labelSmall?.copyWith(
                                  color: palette.textSecondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              durationLabel,
                              style: text.labelSmall?.copyWith(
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
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Decorative bars, with elapsed time supplied by the audio player.
/// Move the clip window and counter-translate the ink so bars stay registered.
class _VoiceWave extends StatelessWidget {
  const _VoiceWave({required this.progress, required this.ink});
  final double progress;
  final Color ink;
  @override
  Widget build(BuildContext context) {
    final dx =
        (1 - progress) *
        (Directionality.of(context) == TextDirection.ltr ? -1 : 1);
    Widget bars(Color color) =>
        RepaintBoundary(child: CustomPaint(painter: _Bars(color)));
    return Stack(
      fit: StackFit.expand,
      children: [
        bars(ink.withValues(alpha: .34)),
        if (progress > 0)
          FractionalTranslation(
            translation: Offset(dx, 0),
            child: ClipRect(
              child: FractionalTranslation(
                translation: Offset(-dx, 0),
                child: bars(ink),
              ),
            ),
          ),
      ],
    );
  }
}

class _Bars extends CustomPainter {
  const _Bars(this.color);
  final Color color;
  static const heights = [
    6,
    10,
    18,
    13,
    8,
    21,
    30,
    23,
    12,
    16,
    9,
    6,
    13,
    25,
    19,
    28,
    14,
    9,
    16,
    8,
    5,
    10,
    19,
    24,
    14,
    8,
  ];
  @override
  void paint(Canvas c, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final count = (size.width / 5).floor();
    for (int i = 0; i < count; i++) {
      final x = (i + .5) * size.width / count;
      final h = heights[i % heights.length] / 2;
      c.drawLine(
        Offset(x, size.height / 2 - h),
        Offset(x, size.height / 2 + h),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.color != color;
}
