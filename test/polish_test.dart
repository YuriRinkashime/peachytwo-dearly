import 'dart:io';

import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/updater/changelog_markdown_view.dart';
import 'package:dearly/core/widgets/ambient_petals.dart';
import 'package:dearly/features/chat/domain/chat_models.dart';
import 'package:dearly/features/chat/presentation/widgets/voice_note_service.dart';
import 'package:dearly/features/doodle/presentation/widgets/doodle_pad_sheet.dart';
import 'package:dearly/features/goals/presentation/widgets/mason_jar.dart';
import 'package:dearly/features/goals/presentation/widgets/wax_letter.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/presentation/widgets/mood_status_section.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/pet/presentation/widgets/couple_pet_illustration.dart';
import 'package:dearly/features/pet/presentation/widgets/cozy_room.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _Playback extends ChatVoicePlaybackController {
  Duration elapsed = const Duration(seconds: 10);
  @override
  bool isActive(String messageId) => true;
  @override
  Duration positionFor(String messageId) => elapsed;
  @override
  Future<void> seek(String messageId, Duration target) async {
    elapsed = target;
    notifyListeners();
  }
}

Widget _screen(
  Widget child, {
  GraphicsQuality tier = GraphicsQuality.balanced,
  bool reduce = false,
}) {
  return ProviderScope(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: DearlyThemeId.strawberryMilk.toThemeData(graphicsQuality: tier),
      themeAnimationDuration: Duration.zero,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(360, 760),
          disableAnimations: reduce,
        ),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  test('in-app highlights parse as headings and feature bullets', () {
    final text = File('docs/releases/v0.10.0.md').readAsStringSync();
    final blocks = ChangelogMarkdownParser.parseBlocks(text);
    expect(blocks.whereType<ChangelogHeadingBlock>().length, greaterThan(2));
    expect(
      blocks.whereType<ChangelogBulletBlock>().length,
      greaterThanOrEqualTo(9),
    );
    expect(blocks.whereType<ChangelogParagraphBlock>(), isEmpty);
  });

  for (final tier in GraphicsQuality.values) {
    testWidgets('pet reactions and idle motion at ${tier.label}', (
      tester,
    ) async {
      Widget scene(int count, {bool reduce = false}) => _screen(
        Center(
          child: SizedBox(
            width: 280,
            child: CozyRoom(
              backdrop: PetRoomBackdrop.sunnyWindow,
              props: PetRoomProp.values.toSet(),
              child: CouplePetIllustration(
                species: PetSpecies.peachCat,
                stage: PetStage.companion,
                reaction: (count, PetCareAction.cuddle),
              ),
            ),
          ),
        ),
        tier: tier,
        reduce: reduce,
      );
      await tester.pumpWidget(scene(0));
      await tester.pump();
      expect(
        find.byType(AmbientPetals),
        tier == GraphicsQuality.high ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(scene(1));
      await tester.pump(const Duration(milliseconds: 160));
      expect(
        find.byIcon(Icons.favorite_rounded),
        tier == GraphicsQuality.lite ? findsNothing : findsNWidgets(2),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byIcon(Icons.favorite_rounded), findsNothing);
      if (tier != GraphicsQuality.high) await tester.pumpAndSettle();
      await tester.pumpWidget(scene(2, reduce: true));
      await tester.pumpAndSettle();
      expect(find.byType(AmbientPetals), findsNothing);
      expect(find.byIcon(Icons.favorite_rounded), findsNothing);
    });
  }

  testWidgets(
    'jar celebrates upward milestones only and stops for reduced motion',
    (tester) async {
      Future<void> show(double progress, {bool reduce = false}) =>
          tester.pumpWidget(
            _screen(
              Center(child: MasonJar(progress: progress)),
              reduce: reduce,
            ),
          );
      await show(.2);
      await tester.pumpAndSettle();
      await show(.25);
      await tester.pump(const Duration(milliseconds: 160));
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNWidgets(2));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
      await show(.1);
      await tester.pump(const Duration(milliseconds: 160));
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
      await show(1, reduce: true);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
      expect(find.bySemanticsLabel('Date fund'), findsOneWidget);
    },
  );

  testWidgets(
    'wax seal lifts once on first read and skips motion when reduced',
    (tester) async {
      Future<void> show({bool reduce = false, bool reveal = true}) =>
          tester.pumpWidget(
            _screen(
              Center(child: WaxLetter(open: true, reveal: reveal)),
              tier: GraphicsQuality.high,
              reduce: reduce,
            ),
          );
      final seal = find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is ShapeDecoration &&
            (widget.decoration as ShapeDecoration).shape is StarBorder,
      );
      await show();
      expect(seal, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      expect(seal, findsOneWidget);
      await tester.pumpAndSettle();
      expect(seal, findsNothing);
      await show(reveal: false);
      expect(seal, findsNothing);
      await show(reduce: true);
      expect(seal, findsNothing);
    },
  );

  testWidgets('voice waveform supports seeking in both bubble directions', (
    tester,
  ) async {
    final player = _Playback();
    addTearDown(player.dispose);
    for (final mine in [true, false]) {
      await tester.pumpWidget(
        _screen(
          Center(
            child: VoiceNoteBubble(
              message: CoupleMessage(
                id: 'voice',
                coupleId: 'c',
                senderId: 'sender',
                body: '',
                createdAt: DateTime.utc(2026),
                audioPath: 'clip',
                audioDurationMs: 20000,
              ),
              signedUrl: 'clip',
              isResolvingUrl: false,
              playback: player,
              isMine: mine,
            ),
          ),
        ),
      );
      final bar = find.byType(Slider);
      final rect = tester.getRect(bar);
      await tester.tapAt(
        Offset(rect.left + rect.width * (mine ? .75 : .25), rect.center.dy),
      );
      await tester.pumpAndSettle();
      expect(player.elapsed.inMilliseconds, closeTo(mine ? 15000 : 5000, 800));
      expect(tester.widget<Slider>(bar).value, player.elapsed.inMilliseconds);
    }
  });
  testWidgets('360dp studio tools keep the canvas and eraser accessible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_screen(const DoodlePadSheet()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('thick brush'));
    await tester.tap(find.byTooltip('Eraser'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.auto_fix_normal_rounded),
          )
          .isSelected,
      isTrue,
    );
    expect(
      find.byKey(const ValueKey('doodle-canvas')).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('360dp cards with long playing titles and active countdowns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    PartnerStatus status(NowPlayingType type) => PartnerStatus(
      userId: type.name,
      coupleId: 'c',
      moodEmoji: '',
      moodLabel: 'Happy',
      updatedAt: now,
      statusExpiresAt: now.add(const Duration(hours: 2)),
      nowPlayingType: type,
      nowPlayingTitle: '${type.name} on a long summer evening',
      nowPlayingUrl: 'https://example.org',
    );
    await tester.pumpWidget(
      _screen(
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              MoodStatusSection(
                myName: 'Me',
                partnerName: 'Partner',
                myAvatar: AvatarPreset.presets[0],
                partnerAvatar: AvatarPreset.presets[1],
                myStatus: status(NowPlayingType.music),
                partnerStatus: status(NowPlayingType.watching),
              ),
              const Row(
                children: [
                  MasonJar(progress: 0),
                  MasonJar(progress: .55),
                  MasonJar(progress: 1),
                ],
              ),
              const Row(
                children: [WaxLetter(), WaxLetter(open: true, reveal: true)],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.album_rounded), findsOneWidget);
    expect(find.byIcon(Icons.local_movies_rounded), findsOneWidget);
    expect(find.byIcon(Icons.schedule_rounded), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('all saved room backdrops support the full prop collection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _screen(
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final room in PetRoomBackdrop.values)
              SizedBox(
                width: 280,
                child: CozyRoom(
                  backdrop: room,
                  props: PetRoomProp.values.toSet(),
                  child: const CouplePetIllustration(
                    species: PetSpecies.peachCat,
                    stage: PetStage.companion,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CozyRoom), findsNWidgets(PetRoomBackdrop.values.length));
    expect(tester.takeException(), isNull);
  });
}
