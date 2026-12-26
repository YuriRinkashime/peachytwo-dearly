import 'dart:io';

import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/updater/changelog_markdown_view.dart';
import 'package:dearly/core/widgets/dearly_avatar.dart';
import 'package:dearly/core/widgets/dearly_icons.dart';
import 'package:dearly/core/widgets/dearly_preset_avatars.dart';
import 'package:dearly/core/widgets/profile_preview_sheet.dart';
import 'package:dearly/core/widgets/reaction_burst.dart';
import 'package:dearly/features/chat/presentation/widgets/chat_wallpaper_layer.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/pet/presentation/widgets/couple_pet_illustration.dart';
import 'package:dearly/features/pet/presentation/widgets/pet_minigame_sheet.dart';
import 'package:dearly/features/play/domain/play_models.dart';
import 'package:dearly/features/play/presentation/widgets/most_likely_view.dart';
import 'package:dearly/features/settings/presentation/widgets/feedback_report_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void narrow(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
  }

  Widget app(
    Widget body, {
    DearlyThemeId theme = DearlyThemeId.strawberryMilk,
    GraphicsQuality quality = GraphicsQuality.balanced,
    bool reduced = false,
  }) => ProviderScope(
    child: MaterialApp(
      theme: theme.toThemeData(graphicsQuality: quality),
      themeAnimationDuration: Duration.zero,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: Scaffold(body: body),
        ),
      ),
    ),
  );

  testWidgets('Release highlights render in the narrow update sheet', (
    tester,
  ) async {
    narrow(tester);
    final notes = File('docs/releases/v1.0.0.md').readAsStringSync();
    final blocks = ChangelogMarkdownParser.parseBlocks(notes);
    expect(blocks.first, isA<ChangelogHeadingBlock>());
    expect(blocks.whereType<ChangelogBulletBlock>(), hasLength(8));
    await tester.pumpWidget(
      app(
        SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ChangelogMarkdownView(markdown: notes),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Stored avatar identifiers render vector portraits with no emoji text',
    (tester) async {
      const ids = [
        'cat',
        'bunny',
        'bear',
        'sakura',
        'peach',
        'puppy',
        'panda',
        'star',
        'strawberry',
        'teddy',
        'blossom',
        'cloud',
      ];
      for (final id in ids) {
        expect(AvatarPreset.fromStorageValue(id).storageValue, 'preset:$id');
        expect(AvatarPreset.fromStorageValue('preset:$id').id, id);
      }
      await tester.pumpWidget(
        app(
          Wrap(
            children: [
              for (final id in ids) DearlyAvatar(avatarUrl: 'preset:$id'),
            ],
          ),
        ),
      );
      expect(find.byType(DearlyPresetAvatar), findsNWidgets(ids.length));
      expect(
        find.descendant(
          of: find.byType(DearlyAvatar),
          matching: find.byType(Text),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('All Pet 3.0 outfits paint at each stage on every species', (
    tester,
  ) async {
    for (final stage in PetStage.values) {
      await tester.pumpWidget(
        app(
          Wrap(
            children: [
              for (final species in PetSpecies.values)
                for (final outfit in [
                  PetAccessory.flowerCrown,
                  PetAccessory.cozyHoodie,
                  PetAccessory.tinyGlasses,
                  PetAccessory.strawberryHat,
                ])
                  CouplePetIllustration(
                    species: species,
                    stage: stage,
                    accessory: outfit,
                    animate: false,
                  ),
            ],
          ),
        ),
      );
      expect(find.byType(CouplePetIllustration), findsNWidgets(16));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Burst restarts, follows the graphics tier and cancels on reduced motion',
    (tester) async {
      final key = GlobalKey<ReactionBurstState>();
      Future<void> show(GraphicsQuality quality, {bool reduced = false}) async {
        await tester.pumpWidget(
          app(
            Center(
              child: SizedBox(
                width: 70,
                height: 40,
                child: ReactionBurst(key: key, emoji: '✨'),
              ),
            ),
            quality: quality,
            reduced: reduced,
          ),
        );
        key.currentState!.play();
        await tester.pump(const Duration(milliseconds: 160));
      }

      await show(GraphicsQuality.lite);
      expect(find.text('✨'), findsNothing);
      await show(GraphicsQuality.balanced);
      expect(find.text('✨'), findsOneWidget);
      expect(find.byType(DearlyIcon), findsNothing);
      await show(GraphicsQuality.high);
      expect(find.byType(DearlyIcon), findsNWidgets(2));
      await show(GraphicsQuality.high, reduced: true);
      expect(find.text('✨'), findsNothing);
      await show(GraphicsQuality.high);
      await tester.pumpAndSettle();
      expect(find.text('✨'), findsNothing);
    },
  );

  testWidgets(
    'Catch the Peach keeps Lite targets still and hit tests transformed tokens',
    (tester) async {
      narrow(tester);
      for (final quality in GraphicsQuality.values) {
        await tester.pumpWidget(
          app(
            PetMinigameSheet(
              key: ValueKey(quality),
              pet: CouplePet(
                coupleId: 'c',
                species: PetSpecies.peachCat,
                name: 'Peaches',
                xp: 125,
                stage: PetStage.companion,
                treats: 5,
                hunger: 80,
                happiness: 80,
                energy: 80,
                updatedAt: DateTime.now(),
              ),
              onSubmitScore: (_) async => const PetMinigameResult(ok: true),
            ),
            quality: quality,
          ),
        );
        await tester.tap(find.byKey(const ValueKey('pet-minigame-start-btn')));
        await tester.pump();
        final token = find.byKey(const ValueKey('minigame-item-2'));
        final start = tester.getCenter(token);
        await tester.pump(const Duration(milliseconds: 40));
        expect(
          tester.getCenter(token) == start,
          quality == GraphicsQuality.lite,
        );
        await tester.tap(token);
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(token, findsNothing);
        expect(find.text('Score: 0'), findsNothing);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final theme in DearlyThemeId.values) {
    testWidgets(
      '${theme.label} at 360dp fits wallpapers, profiles, feedback and both vote lists',
      (tester) async {
        narrow(tester);
        Future<void> show(Widget body) async {
          await tester.pumpWidget(
            app(body, theme: theme, quality: GraphicsQuality.high),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await show(const ChatWallpaperPickerSheet());
        expect(find.byType(ChatWallpaperLayer), findsNWidgets(5));
        await show(
          ProfilePreviewSheet(
            data: ProfilePreviewData(
              nickname: 'A long partner nickname',
              avatarUrl: 'preset:panda',
              bio: 'Sharing this tiny corner of our world.',
              birthday: DateTime(2004, 9, 22),
              isPartner: true,
            ),
          ),
        );
        expect(find.text('Chat'), findsOneWidget);
        await show(const FeedbackReportSheet());
        expect(
          find.byKey(const ValueKey('feedback-submit-button')),
          findsOneWidget,
        );
        final now = DateTime.utc(2026, 12, 1);
        await show(
          CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: MostLikelyView(
                  rounds: [
                    LikelyRound(
                      id: 'a',
                      coupleId: 'c',
                      promptText: 'Who would bring home a puppy?',
                      createdAt: now,
                    ),
                    LikelyRound(
                      id: 'b',
                      coupleId: 'c',
                      promptText: 'Who would adopt a kitten?',
                      createdAt: now,
                      bothVotedAt: now,
                      votes: [
                        for (final id in ['me', 'partner'])
                          LikelyVote(
                            id: id,
                            roundId: 'b',
                            coupleId: 'c',
                            voterId: id,
                            pickedUserId: id,
                            votedAt: now,
                          ),
                      ],
                    ),
                  ],
                  myUserId: 'me',
                  partnerUserId: 'partner',
                  myName: 'Me',
                  partnerName: 'A very long partner nickname',
                  myAvatarEmoji: '🐰',
                  partnerAvatarEmoji: '🍑',
                  onCreatePresetRound: () async {},
                  onCreateCustomRound: (_) async {},
                  onSubmitVote: (_, {pickedUserId, isNobody = false}) async {},
                  onDeleteRound: (_) async {},
                ),
              ),
            ],
          ),
        );
        await tester.ensureVisible(find.text('Answered (1)'));
        await tester.tap(find.text('Answered (1)'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('likely-answered-summary')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
