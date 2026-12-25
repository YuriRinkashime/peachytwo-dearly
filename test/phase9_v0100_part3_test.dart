import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/storage/dearly_media_service.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/home_widget_sync.dart';
import 'package:dearly/features/chat/data/chat_repository.dart';
import 'package:dearly/features/chat/domain/chat_models.dart';
import 'package:dearly/features/chat/presentation/chat_providers.dart';
import 'package:dearly/features/chat/presentation/chat_screen.dart';
import 'package:dearly/features/chat/presentation/widgets/voice_note_service.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/settings/presentation/settings_screen.dart';

class _StubChatMessagesController extends CoupleMessagesController {
  _StubChatMessagesController(this._messages);
  final List<CoupleMessage> _messages;

  @override
  Future<List<CoupleMessage>> build() async => _messages;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // ---------------------------------------------------------------------------
  // 1. Voice Note Model, Formatting, Validation & Payload Mapping
  // ---------------------------------------------------------------------------
  group('Voice Note message model & duration formatting', () {
    test('DearlyMediaService accepts voice/ storage paths', () {
      expect(
        DearlyMediaService.isCustomStoragePath('voice/couple-1/vn_12345.m4a'),
        isTrue,
      );
      expect(
        DearlyMediaService.isCustomStoragePath('audio/couple-1/vn_12345.m4a'),
        isFalse,
      );
    });

    test('ChatVoiceLogic formats durations and clamps bounds cleanly', () {
      expect(ChatVoiceLogic.formatDurationMs(null), equals('0:00'));
      expect(ChatVoiceLogic.formatDurationMs(0), equals('0:00'));
      expect(ChatVoiceLogic.formatDurationMs(500), equals('0:01'));
      expect(ChatVoiceLogic.formatDurationMs(18000), equals('0:18'));
      expect(ChatVoiceLogic.formatDurationMs(60000), equals('1:00'));
      expect(
        ChatVoiceLogic.formatDuration(const Duration(seconds: 7)),
        equals('0:07'),
      );
      expect(
        ChatVoiceLogic.formatDuration(const Duration(seconds: 60)),
        equals('1:00'),
      );
      expect(
        ChatVoiceLogic.formatDuration(const Duration(seconds: -5)),
        equals('0:00'),
      );

      expect(ChatVoiceLogic.isValidDurationMs(499), isFalse);
      expect(ChatVoiceLogic.isValidDurationMs(500), isTrue);
      expect(ChatVoiceLogic.isValidDurationMs(60000), isTrue);
      expect(ChatVoiceLogic.isValidDurationMs(65000), isTrue);
      expect(ChatVoiceLogic.isValidDurationMs(65001), isFalse);

      expect(ChatVoiceLogic.clampDurationMs(100), equals(500));
      expect(ChatVoiceLogic.clampDurationMs(18250), equals(18250));
      expect(ChatVoiceLogic.clampDurationMs(90000), equals(65000));
    });

    test('CoupleMessage parses audio fields, validates drafts & formats replies', () {
      final msg = CoupleMessage.fromJson({
        'id': 'm-voice-1',
        'couple_id': 'c1',
        'sender_id': 'u2',
        'body': '',
        'audio_path': 'voice/c1/vn_1.m4a',
        'audio_duration_ms': 18000,
        'created_at': '2026-12-26T01:00:00Z',
      });

      expect(msg.hasVoiceNote, isTrue);
      expect(msg.hasBody, isFalse);
      expect(msg.hasPhoto, isFalse);
      expect(msg.audioPath, equals('voice/c1/vn_1.m4a'));
      expect(msg.audioDurationMs, equals(18000));
      expect(msg.formattedVoiceDuration, equals('0:18'));
      expect(msg.voiceDuration, equals(const Duration(seconds: 18)));

      final reacted = msg.copyWith(reactionEmoji: '❤️');
      expect(reacted.audioPath, equals('voice/c1/vn_1.m4a'));
      expect(reacted.audioDurationMs, equals(18000));
      expect(reacted.reactionEmoji, equals('❤️'));

      expect(
        ChatMessageLogic.isValidDraft(
          body: '',
          audioPath: 'voice/c1/vn_1.m4a',
        ),
        isTrue,
      );
      expect(
        ChatMessageLogic.isValidDraft(body: '   '),
        isFalse,
      );
      expect(
        ChatMessageLogic.replyPreviewText(msg),
        equals('🎙️ Voice note (0:18)'),
      );

      final payload = ChatRepository.buildSendMessagePayload(
        coupleId: 'c1',
        senderId: 'u1',
        body: '',
        audioPath: 'voice/c1/vn_1.m4a',
        audioDurationMs: 18000,
      );
      expect(payload['audio_path'], equals('voice/c1/vn_1.m4a'));
      expect(payload['audio_duration_ms'], equals(18000));
    });
  });

  // ---------------------------------------------------------------------------
  // 2. Safe Non-Android Voice & Widget No-Op Guards
  // ---------------------------------------------------------------------------
  group('Safe non-Android voice & widget no-op guards', () {
    test('runtime guards return false in Flutter tests and non-Android targets', () {
      expect(ChatVoiceLogic.isAudioRuntimeSupported(), isFalse);
      expect(
        ChatVoiceLogic.isAudioRuntimeSupported(
          isWeb: false,
          platform: TargetPlatform.iOS,
          isFlutterTest: false,
        ),
        isFalse,
      );
      expect(
        ChatVoiceLogic.isAudioRuntimeSupported(
          isWeb: false,
          platform: TargetPlatform.android,
          isFlutterTest: false,
        ),
        isTrue,
      );

      expect(DearlyHomeWidgetPayloads.isWidgetRuntimeSupported(), isFalse);
      expect(
        DearlyHomeWidgetPayloads.isWidgetRuntimeSupported(
          isWeb: false,
          platform: TargetPlatform.windows,
          isFlutterTest: false,
        ),
        isFalse,
      );
      expect(
        DearlyHomeWidgetPayloads.isWidgetRuntimeSupported(
          isWeb: false,
          platform: TargetPlatform.android,
          isFlutterTest: false,
        ),
        isTrue,
      );
    });

    test('ChatVoiceRecorder & ChatVoicePlaybackController safely no-op in tests', () async {
      final recorder = ChatVoiceRecorder();
      expect(recorder.isSupported, isFalse);
      expect(
        await recorder.startRecording(),
        equals(VoiceRecordStartStatus.unsupported),
      );
      expect(await recorder.stopAndCapture(), isNull);
      await recorder.cancel();
      await recorder.dispose();

      final playback = ChatVoicePlaybackController();
      expect(playback.isSupported, isFalse);
      await playback.togglePlayPause(
        messageId: 'm1',
        url: 'https://example.com/vn.m4a',
        knownDurationMs: 12000,
      );
      expect(playback.isPlaying, isFalse);
      await playback.seek('m1', const Duration(seconds: 4));
      await playback.stop();
      playback.dispose();
    });

    test('DearlyHomeWidgetSync safely no-ops when unsupported and writes when supported', () async {
      final noopSync = DearlyHomeWidgetSync();
      expect(noopSync.isSupported, isFalse);
      expect(
        await noopSync.syncMoodWidget(partnerName: 'Yuri'),
        isFalse,
      );
      expect(await noopSync.isRequestPinWidgetSupported(), isFalse);
      expect(await noopSync.requestPinWidget(DearlyHomeWidgetId.mood), isFalse);
      expect(await noopSync.getInitialLaunchUri(), isNull);

      final saved = <String, Object?>{};
      final updatedWidgets = <String>[];
      final pinnedWidgets = <String>[];

      final activeSync = DearlyHomeWidgetSync(
        supportedOverride: true,
        saveData: (key, value) async {
          saved[key] = value;
          return true;
        },
        updateWidget: (name) async {
          updatedWidgets.add(name);
          return true;
        },
        checkPinSupport: () async => true,
        requestPin: (name) async {
          pinnedWidgets.add(name);
        },
      );

      final ok = await activeSync.syncPetWidget(pet: null);
      expect(ok, isTrue);
      expect(saved[DearlyHomeWidgetKeys.petName], equals('Adopt your pet'));
      expect(
        updatedWidgets,
        equals([DearlyHomeWidgetId.pet.qualifiedAndroidName]),
      );

      expect(await activeSync.isRequestPinWidgetSupported(), isTrue);
      expect(await activeSync.requestPinWidget(DearlyHomeWidgetId.pet), isTrue);
      expect(
        pinnedWidgets,
        equals([DearlyHomeWidgetId.pet.qualifiedAndroidName]),
      );
    });
  });

  // ---------------------------------------------------------------------------
  // 3. DearlyHomeWidgetPayloads Payload Mapping & Deep-Link Parsing
  // ---------------------------------------------------------------------------
  group('DearlyHomeWidgetPayloads mapping', () {
    final now = DateTime.utc(2026, 12, 26, 12, 0);

    test('maps Us Right Now mood, countdown timer, note & featured countdown', () {
      final status = PartnerStatus(
        userId: 'u2',
        coupleId: 'c1',
        moodEmoji: '☕',
        moodLabel: 'Craving coffee',
        statusNote: 'Study sprint at the cafe',
        statusExpiresAt: now.add(const Duration(hours: 1, minutes: 20)),
        updatedAt: now.subtract(const Duration(minutes: 5)),
      );
      final countdown = CoupleCountdown(
        id: 'cd1',
        coupleId: 'c1',
        title: 'Next Visit',
        targetDate: DateTime(2027, 1, 5),
        iconEmoji: '✈️',
        isPrimary: true,
        createdAt: now,
      );

      final payload = DearlyHomeWidgetPayloads.buildMoodPayload(
        partnerName: 'Yuri',
        partnerStatus: status,
        countdowns: [countdown],
        now: now,
      );

      expect(payload[DearlyHomeWidgetKeys.moodPartnerName], equals('Yuri'));
      expect(payload[DearlyHomeWidgetKeys.moodEmoji], equals('☕'));
      expect(payload[DearlyHomeWidgetKeys.moodLabel], equals('Craving coffee'));
      expect(
        payload[DearlyHomeWidgetKeys.moodCountdownBadge],
        equals('1h 20m left'),
      );
      expect(
        payload[DearlyHomeWidgetKeys.moodNote],
        equals('“Study sprint at the cafe”'),
      );
      expect(
        payload[DearlyHomeWidgetKeys.moodNextEvent],
        equals('✈️ Next Visit · In 10 days'),
      );

      // Expired status falls back gracefully and uses Monthsary when enabled.
      final expiredStatus = status.copyWith(
        statusExpiresAt: now.subtract(const Duration(minutes: 2)),
      );
      final fallback = DearlyHomeWidgetPayloads.buildMoodPayload(
        partnerName: 'Yuri',
        partnerStatus: expiredStatus,
        anniversaryDate: DateTime(2026, 6, 30),
        celebrateMonthsary: true,
        now: now,
      );
      expect(
        fallback[DearlyHomeWidgetKeys.moodLabel],
        equals('Thinking of you'),
      );
      expect(fallback[DearlyHomeWidgetKeys.moodCountdownBadge], isEmpty);
      expect(
        fallback[DearlyHomeWidgetKeys.moodNextEvent],
        contains('Monthsary'),
      );
    });

    test('maps Sticky Love Note payload with author, tint & hearted state', () {
      final note = LoveNote(
        id: 'ln1',
        coupleId: 'c1',
        authorId: 'u2',
        content: 'Don’t forget your umbrella today 🌧️💕',
        paperTint: LoveNoteTint.lavender,
        isHearted: true,
        createdAt: now.subtract(const Duration(minutes: 15)),
      );

      final payload = DearlyHomeWidgetPayloads.buildNotePayload(
        latestNote: note,
        myUserId: 'u1',
        myName: 'Alex',
        partnerName: 'Yuri',
        now: now,
      );

      expect(
        payload[DearlyHomeWidgetKeys.noteContent],
        equals('Don’t forget your umbrella today 🌧️💕'),
      );
      expect(
        payload[DearlyHomeWidgetKeys.noteAuthor],
        equals('From Yuri · 15m ago'),
      );
      expect(payload[DearlyHomeWidgetKeys.noteTint], equals('lavender'));
      expect(payload[DearlyHomeWidgetKeys.noteHearted], isTrue);

      final empty = DearlyHomeWidgetPayloads.buildNotePayload(
        latestNote: null,
        myUserId: 'u1',
        myName: 'Alex',
        partnerName: 'Yuri',
        now: now,
      );
      expect(empty[DearlyHomeWidgetKeys.noteTint], equals('blush'));
      expect(empty[DearlyHomeWidgetKeys.noteHearted], isFalse);
    });

    test('maps Couple Pet payload for happy, hungry & adventure states', () {
      final happyPet = CouplePet(
        coupleId: 'c1',
        species: PetSpecies.peachCat,
        name: 'Mochi',
        xp: 140,
        stage: PetStage.companion,
        treats: 4,
        hunger: 88,
        happiness: 90,
        energy: 85,
        careStreak: 7,
        updatedAt: now,
      );
      final happyPayload = DearlyHomeWidgetPayloads.buildPetPayload(
        pet: happyPet,
        now: now,
      );
      expect(happyPayload[DearlyHomeWidgetKeys.petName], equals('Mochi'));
      expect(
        happyPayload[DearlyHomeWidgetKeys.petSpeciesStage],
        equals('🐱 Companion'),
      );
      expect(
        happyPayload[DearlyHomeWidgetKeys.petSummary],
        equals('Full & happy ✨'),
      );
      expect(
        happyPayload[DearlyHomeWidgetKeys.petStreak],
        equals('🔥 7d care streak · 4 treats'),
      );

      final hungryPet = CouplePet(
        coupleId: 'c1',
        species: PetSpecies.mochiBunny,
        name: 'Puff',
        xp: 45,
        stage: PetStage.baby,
        treats: 2,
        hunger: 35,
        happiness: 80,
        energy: 80,
        careStreak: 2,
        updatedAt: now,
      );
      final hungryPayload = DearlyHomeWidgetPayloads.buildPetPayload(
        pet: hungryPet,
        now: now,
      );
      expect(
        hungryPayload[DearlyHomeWidgetKeys.petSummary],
        equals('Hungry for a treat! 🍑'),
      );
      expect(
        hungryPayload[DearlyHomeWidgetKeys.petSpeciesStage],
        equals('🐰 Baby Pal'),
      );
    });

    test('parses widget launch URIs to expected in-app routes', () {
      expect(
        DearlyHomeWidgetPayloads.parseLaunchRoute(
          Uri.parse('dearly://widget/home'),
        ),
        equals('/home'),
      );
      expect(
        DearlyHomeWidgetPayloads.parseLaunchRoute(
          Uri.parse('dearly://widget/pet'),
        ),
        equals('/pet'),
      );
      expect(DearlyHomeWidgetPayloads.parseLaunchRoute(null), isNull);
    });
  });

  // ---------------------------------------------------------------------------
  // 4. Widget Tests: Voice Note UI in ChatScreen & Widgets Row in SettingsScreen
  // ---------------------------------------------------------------------------
  group('Voice Note & Home Widgets UI integration', () {
    testWidgets('CoupleChatScreen shows mic button when empty, send when typing, and renders VoiceNoteBubble', (
      tester,
    ) async {
      final voiceMsg = CoupleMessage(
        id: 'm-vn-1',
        coupleId: 'c1',
        senderId: 'u2',
        body: '',
        audioPath: 'voice/c1/vn_demo.m4a',
        audioDurationMs: 18000,
        createdAt: DateTime.utc(2026, 12, 26, 12, 0),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatCurrentUserIdProvider.overrideWithValue('u1'),
            coupleMessagesProvider.overrideWith(
              () => _StubChatMessagesController([voiceMsg]),
            ),
            signedMediaUrlProvider(
              'voice/c1/vn_demo.m4a',
            ).overrideWith((ref) async => 'https://example.com/vn_demo.m4a'),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const CoupleChatScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Voice note bubble renders cleanly with play icon, slider, and duration
      expect(find.text('Voice note'), findsOneWidget);
      expect(find.text('0:18'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

      // Composer shows Mic button when input is empty
      expect(find.byKey(const ValueKey('voice-mic-button')), findsOneWidget);
      expect(find.byIcon(Icons.send_rounded), findsNothing);

      // Typing text swaps Mic button to Send button
      await tester.enterText(find.byType(TextField), 'Good morning!');
      await tester.pump();
      expect(find.byKey(const ValueKey('voice-mic-button')), findsNothing);
      expect(find.byIcon(Icons.send_rounded), findsOneWidget);
    });

    testWidgets('SettingsScreen exposes Home Screen Widgets row and bottom sheet', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rowFinder = find.text('Home Screen Widgets');
      await tester.scrollUntilVisible(rowFinder, 250);
      expect(rowFinder, findsOneWidget);

      await tester.tap(rowFinder);
      await tester.pumpAndSettle();

      expect(find.text('Android Home Screen Widgets'), findsOneWidget);
      expect(find.text('Us Right Now'), findsOneWidget);
      expect(find.text('Sticky Love Note'), findsOneWidget);
      expect(find.text('Couple Pet'), findsOneWidget);
      expect(find.text('Sync Widgets Now'), findsOneWidget);
    });
  });
}
