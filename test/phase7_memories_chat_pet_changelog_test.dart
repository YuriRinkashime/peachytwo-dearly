import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/storage/dearly_media_service.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/updater/changelog_markdown_view.dart';
import 'package:dearly/core/updater/semver.dart';
import 'package:dearly/core/updater/update_service.dart';
import 'package:dearly/core/updater/update_sheet.dart';
import 'package:dearly/core/widgets/photo_preview.dart';
import 'package:dearly/features/chat/domain/chat_models.dart';
import 'package:dearly/features/chat/presentation/chat_providers.dart';
import 'package:dearly/features/chat/presentation/chat_screen.dart';
import 'package:dearly/features/home/home_tab_screen.dart';
import 'package:dearly/features/memories/domain/memory_models.dart';
import 'package:dearly/features/memories/memories_screen.dart';
import 'package:dearly/features/memories/presentation/memories_providers.dart';
import 'package:dearly/features/memories/presentation/widgets/memory_post_card.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/pet/presentation/couple_pet_screen.dart';
import 'package:dearly/features/pet/presentation/pet_providers.dart';
import 'package:dearly/features/pet/presentation/widgets/couple_pet_home_card.dart';
import 'package:dearly/features/pet/presentation/widgets/couple_pet_illustration.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSessionController extends CoupleSessionController {
  _FakeSessionController(this._session);
  final CoupleSessionState _session;

  @override
  Future<CoupleSessionState> build() async => _session;
}

class _FakeMemoriesController extends MemoriesController {
  _FakeMemoriesController(this._initial);
  final MemoriesFeedState _initial;

  @override
  Future<MemoriesFeedState> build() async => _initial;
}

class _FakeChatController extends CoupleMessagesController {
  _FakeChatController(this._initial);
  final List<CoupleMessage> _initial;

  @override
  Future<List<CoupleMessage>> build() async => _initial;

  @override
  Future<void> markPartnerMessagesRead() async {}
}

class _FakePetController extends CouplePetController {
  _FakePetController(this._initial);
  final CouplePet? _initial;

  @override
  Future<CouplePet?> build() async => _initial;
}

CoupleSessionState _pairedSession({String partner = 'Mochi'}) {
  return CoupleSessionState(
    profile: const UserProfile(
      id: 'user-a',
      nickname: 'Yuri',
      avatarUrl: 'preset:peach',
      coupleId: 'couple-1',
      onboardingCompleted: true,
    ),
    partnerProfile: UserProfile(
      id: 'user-b',
      nickname: partner,
      avatarUrl: 'preset:bunny',
      coupleId: 'couple-1',
      onboardingCompleted: true,
    ),
    couple: CoupleSpace(
      id: 'couple-1',
      partnerAId: 'user-a',
      partnerBId: 'user-b',
      coupleType: CoupleType.dating,
      anniversaryDate: DateTime(2025, 6, 14),
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('360dp Home keeps a long chat name and badge beside Boop', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const name = 'PeachyStrawberryMoonlight';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          coupleSessionProvider.overrideWith(
            () => _FakeSessionController(_pairedSession(partner: name)),
          ),
          unreadChatCountProvider.overrideWithValue(38),
        ],
        child: MaterialApp(
          theme: DearlyThemeId.matchaCream.toThemeData(
            graphicsQuality: GraphicsQuality.lite,
          ),
          home: const Scaffold(body: HomeTabScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final chat = find.text('Chat with $name');
    final boop = find.text('Boop');
    final badge = find.text('9+');
    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(chat).overflow, TextOverflow.ellipsis);
    expect(tester.widget<Text>(chat).maxLines, 1);
    expect(tester.getCenter(chat).dy, closeTo(tester.getCenter(boop).dy, 1));
    expect(tester.getRect(boop).right, lessThan(tester.getRect(chat).left));
    expect(tester.getRect(chat).right, lessThan(tester.getRect(badge).left));
    expect(tester.getRect(badge).right, lessThan(340));
    expect(badge.hitTestable(), findsOneWidget);
  });

  testWidgets(
    'compact update sheet pins both actions through long notes in every theme',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final update = AppUpdate(
        installed: const SemVer(0, 7, 1),
        latest: const SemVer(0, 8, 0),
        notes:
            '## Highlights\n${List.filled(36, "- **Hello** `pet`").join("\n")}\n## Last entry',
        url: 'https://example.org/dearly.apk',
      );
      for (final theme in DearlyThemeId.values) {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              key: ValueKey(theme),
              theme: theme.toThemeData(graphicsQuality: GraphicsQuality.lite),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => UpdateSheet.show(context, update),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final install = find.text('Update Now');
        final later = find.text('Later');
        final y = tester.getCenter(install).dy;
        expect(install.hitTestable(), findsOneWidget);
        expect(later.hitTestable(), findsOneWidget);
        expect(find.text('Last entry').hitTestable(), findsNothing);
        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -4000),
        );
        await tester.pumpAndSettle();
        expect(find.text('Last entry').hitTestable(), findsOneWidget);
        expect(tester.getCenter(install).dy, y);
        expect(install.hitTestable(), findsOneWidget);
        expect(later.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(later);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'Chat keeps the composer above the keyboard and jumps back to the newest message',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.reset);
      final messages = List.generate(
        40,
        (i) => CoupleMessage(
          id: 'message-$i',
          body: 'Message $i',
          senderId: 'user-b',
          coupleId: 'couple-1',
          createdAt: DateTime.now().subtract(Duration(minutes: i)),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_pairedSession()),
            ),
            coupleMessagesProvider.overrideWith(
              () => _FakeChatController(messages),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.matchaCream.toThemeData(),
            home: const CoupleChatScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 340));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Jump to latest'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Jump to latest'), findsNothing);
      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 290);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(TextField)).bottom,
        lessThanOrEqualTo(350),
      );
      expect(find.text('Message 0').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Chat places one separator above each local calendar day', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 880));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    CoupleMessage message(String id, DateTime at) => CoupleMessage(
      id: id,
      coupleId: 'couple-1',
      senderId: 'user-b',
      body: id,
      createdAt: at.toUtc(),
    );
    final messages = [
      message('newer', now),
      message('first today', DateTime(now.year, now.month, now.day)),
      message('late', DateTime(now.year, now.month, now.day - 1, 23, 59)),
      message('older', DateTime(2020, 1, 5, 18)),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          coupleSessionProvider.overrideWith(
            () => _FakeSessionController(_pairedSession()),
          ),
          coupleMessagesProvider.overrideWith(
            () => _FakeChatController(messages),
          ),
        ],
        child: MaterialApp(
          theme: DearlyThemeId.midnightLavender.toThemeData(),
          home: const CoupleChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double previous = 0;
    for (final label in [
      'Jan 5, 2020',
      'older',
      'Yesterday',
      'late',
      'Today',
      'first today',
      'newer',
    ]) {
      expect(find.text(label), findsOneWidget);
      final center = tester.getCenter(find.text(label)).dy;
      expect(center, greaterThan(previous));
      previous = center;
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Pet motion pauses outside the viewport and respects both motion settings',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      Future<void> show(
        GraphicsQuality quality, {
        bool reduced = false,
        int count = 0,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.warmPeach.toThemeData(
              graphicsQuality: quality,
            ),
            themeAnimationDuration: Duration.zero,
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    CouplePetIllustration(
                      species: PetSpecies.peachCat,
                      stage: PetStage.companion,
                      reaction: (count, PetCareAction.cuddle),
                    ),
                    const SizedBox(height: 1800),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await show(GraphicsQuality.balanced);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      await show(GraphicsQuality.high);
      expect(tester.binding.hasScheduledFrame, isTrue);
      await show(GraphicsQuality.high, count: 1);
      await tester.pump(const Duration(milliseconds: 240));
      expect(find.byIcon(Icons.favorite_rounded), findsWidgets);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byIcon(Icons.favorite_rounded), findsNothing);
      scroll.jumpTo(350);
      await tester.pump();
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
      scroll.jumpTo(0);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await show(GraphicsQuality.high, reduced: true);
      await tester.pumpAndSettle();
      await show(GraphicsQuality.lite);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  group('ChangelogMarkdownParser & ChangelogMarkdownView', () {
    const sampleReleaseNotes = '''
# What's New in v0.8.0

## Highlights
- Added **Memories Feed** with *private* & public tabs
* Added `CouplePet` with gentle care cooldowns
1. Open [Memories](/memories) to share your first snapshot
2. Tap **Chat** to message your partner

---
SHA-256: `aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa`

## Install & Verify
Download `dearly-v0.8.0.apk` and verify:
SHA-256: `bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb`
''';

    test('strips Install & Verify footer and raw SHA-256 lines cleanly', () {
      final cleaned = ChangelogMarkdownParser.stripInstallAndVerifyFooter(
        sampleReleaseNotes,
      );
      expect(cleaned, contains("What's New in v0.8.0"));
      expect(cleaned, contains('Memories Feed'));
      expect(cleaned, isNot(contains('Install & Verify')));
      expect(cleaned, isNot(contains('SHA-256')));
      expect(cleaned, isNot(contains('dearly-v0.8.0.apk')));
      expect(cleaned.endsWith('---'), isFalse);
    });

    test(
      'parses headings, bullets, numbered items, rules, and inline spans',
      () {
        final blocks = ChangelogMarkdownParser.parseBlocks(sampleReleaseNotes);
        expect(blocks.whereType<ChangelogHeadingBlock>().length, 2);
        expect(blocks.whereType<ChangelogBulletBlock>().length, 2);
        expect(blocks.whereType<ChangelogNumberedBlock>().length, 2);

        final tokens = ChangelogMarkdownParser.parseInline(
          'Added **Memories** with *cozy* `code` and [Release](https://example.com)',
        );
        expect(tokens.whereType<ChangelogBoldToken>().single.text, 'Memories');
        expect(tokens.whereType<ChangelogItalicToken>().single.text, 'cozy');
        expect(tokens.whereType<ChangelogCodeToken>().single.text, 'code');
        final link = tokens.whereType<ChangelogLinkToken>().single;
        expect(link.label, 'Release');
        expect(link.url, 'https://example.com');
      },
    );

    testWidgets(
      'UpdateSheet renders Markdown cleanly without Install & Verify',
      (tester) async {
        const update = AppUpdate(
          installed: SemVer(0, 7, 1),
          latest: SemVer(0, 8, 0),
          notes: sampleReleaseNotes,
          url: 'https://github.com/YuriRinkashime/peachytwo-dearly/releases/download/v0.8.0/dearly-v0.8.0.apk',
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const Scaffold(body: UpdateSheet(update: update)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ChangelogMarkdownView), findsOneWidget);
        expect(find.text("What's New in v0.8.0"), findsOneWidget);
        expect(find.text('Highlights'), findsOneWidget);
        expect(find.text('CouplePet'), findsOneWidget);
        expect(find.textContaining('Install & Verify'), findsNothing);
        expect(find.textContaining('SHA-256'), findsNothing);
      },
    );
  });

  group('Shared Couple Pet math & widgets', () {
    test(
      'stage evolution thresholds match Egg -> Baby (30) -> Companion (120)',
      () {
        expect(CouplePetMath.stageForXp(0), PetStage.egg);
        expect(CouplePetMath.stageForXp(29), PetStage.egg);
        expect(CouplePetMath.stageForXp(30), PetStage.baby);
        expect(CouplePetMath.stageForXp(119), PetStage.baby);
        expect(CouplePetMath.stageForXp(120), PetStage.companion);
        expect(CouplePetMath.stageForXp(250), PetStage.companion);

        expect(CouplePetMath.stageProgress(15), closeTo(0.5, 0.01));
        expect(CouplePetMath.stageProgress(120), 1.0);
      },
    );

    test('gentle decay respects sleepy floor of 20 (never permadeath)', () {
      final oldTime = DateTime.utc(2026, 12, 1, 12, 0);
      final now = DateTime.utc(2026, 12, 24, 12, 0); // 23 days later
      final pet = CouplePet(
        coupleId: 'couple-1',
        species: PetSpecies.peachCat,
        name: 'Mochi',
        xp: 45,
        stage: PetStage.baby,
        treats: 4,
        hunger: 80,
        happiness: 90,
        energy: 70,
        updatedAt: oldTime,
      );

      final stats = CouplePetMath.effectiveStats(pet, now: now);
      expect(stats.fullness, CouplePet.sleepyFloor);
      expect(stats.happiness, CouplePet.sleepyFloor);
      expect(stats.rest, CouplePet.sleepyFloor);
      expect(stats.isSleepy, isTrue);
      expect(CouplePetMath.moodLabel(stats), contains('Sleepy'));
    });

    test('cooldown math enforces Feed 2h, Cuddle 30m, Play 1h, Tuck In 4h', () {
      final now = DateTime.utc(2026, 12, 24, 12, 0);
      final pet = CouplePet(
        coupleId: 'couple-1',
        species: PetSpecies.mochiBunny,
        name: 'Boba',
        xp: 10,
        stage: PetStage.egg,
        treats: 5,
        hunger: 80,
        happiness: 80,
        energy: 80,
        lastFedAt: now.subtract(const Duration(minutes: 40)),
        lastCuddledAt: now.subtract(const Duration(minutes: 31)),
        lastPlayedAt: now.subtract(const Duration(minutes: 15)),
        lastTuckedAt: now.subtract(const Duration(hours: 2)),
        updatedAt: now,
      );

      expect(
        CouplePetMath.remainingCooldownSeconds(
          pet,
          PetCareAction.feed,
          now: now,
        ),
        80 * 60,
      );
      expect(
        CouplePetMath.remainingCooldownSeconds(
          pet,
          PetCareAction.cuddle,
          now: now,
        ),
        0,
      );
      expect(
        CouplePetMath.remainingCooldownSeconds(
          pet,
          PetCareAction.play,
          now: now,
        ),
        45 * 60,
      );
      expect(
        CouplePetMath.remainingCooldownSeconds(
          pet,
          PetCareAction.tuckIn,
          now: now,
        ),
        120 * 60,
      );
      expect(CouplePetMath.formatCooldown(80 * 60), '1h 20m');
      expect(CouplePetMath.formatCooldown(45 * 60), '45m');
    });

    test(
      'last care note formats partner name, verb, pet name, and relative time',
      () {
        final now = DateTime.utc(2026, 12, 24, 14, 0);
        final pet = CouplePet(
          coupleId: 'couple-1',
          species: PetSpecies.matchaBear,
          name: 'Mochi',
          xp: 40,
          stage: PetStage.baby,
          treats: 3,
          hunger: 90,
          happiness: 90,
          energy: 90,
          lastCaredBy: 'user-b',
          lastAction: 'feed',
          updatedAt: now.subtract(const Duration(hours: 1)),
        );

        final note = CouplePetMath.formatLastCareNote(
          pet,
          myUserId: 'user-a',
          myName: 'Yuri',
          partnerName: 'Partner',
          now: now,
        );
        expect(note, 'Partner fed Mochi 1h ago');
      },
    );

    testWidgets(
      'CouplePetScreen shows adoption picker when no pet exists and habitat when adopted',
      (tester) async {
        final session = _pairedSession();

        // 1. Adoption view
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              couplePetProvider.overrideWith(() => _FakePetController(null)),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const CouplePetScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Adopt Your Shared Pet'), findsOneWidget);
        expect(find.text('Peach Cat'), findsOneWidget);
        expect(find.text('Mochi Bunny'), findsOneWidget);

        // 2. Adopted habitat view
        final pet = CouplePet(
          coupleId: 'couple-1',
          species: PetSpecies.lavenderPuppy,
          name: 'Peachy',
          xp: 80,
          stage: PetStage.baby,
          treats: 6,
          hunger: 85,
          happiness: 90,
          energy: 75,
          accessory: PetAccessory.sprout,
          lastCaredBy: 'user-b',
          lastAction: 'cuddle',
          updatedAt: DateTime.now().toUtc(),
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              couplePetProvider.overrideWith(() => _FakePetController(pet)),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const CouplePetScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Peachy'), findsWidgets);
        expect(find.text('🍑 6 Treats'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Cozy Wardrobe'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Feed'), findsOneWidget);
        expect(find.text('Cuddle'), findsOneWidget);
        expect(find.text('Cozy Wardrobe'), findsOneWidget);

        // 3. Home compact card
        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: Scaffold(
              body: CouplePetHomeCard(
                pet: pet,
                myUserId: 'user-a',
                myName: 'Yuri',
                partnerName: 'Mochi',
                onTap: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Peachy'), findsOneWidget);
        expect(find.textContaining('Mochi cuddled Peachy'), findsOneWidget);
      },
    );
  });

  group('Private Partner Chat logic & screen', () {
    test(
      'validates drafts, resolves replies, and counts unread partner messages',
      () {
        expect(ChatMessageLogic.isValidDraft(body: ''), isFalse);
        expect(ChatMessageLogic.isValidDraft(body: '   '), isFalse);
        expect(ChatMessageLogic.isValidDraft(body: 'Hi love!'), isTrue);
        expect(
          ChatMessageLogic.isValidDraft(
            body: '',
            photoPath: 'chat/couple-1/msg_1.jpg',
          ),
          isTrue,
        );
        expect(ChatMessageLogic.isValidDraft(body: 'a' * 1001), isFalse);

        final now = DateTime.utc(2026, 12, 24, 15, 0);
        final photoMsg = CoupleMessage(
          id: 'm1',
          coupleId: 'couple-1',
          senderId: 'user-b',
          body: '',
          photoPath: 'chat/couple-1/p1.jpg',
          createdAt: now.subtract(const Duration(minutes: 5)),
        );
        final replyMsg = CoupleMessage(
          id: 'm2',
          coupleId: 'couple-1',
          senderId: 'user-a',
          body: 'So cute!!',
          replyToId: 'm1',
          readAt: now,
          createdAt: now,
        );
        final unreadPartnerMsg = CoupleMessage(
          id: 'm3',
          coupleId: 'couple-1',
          senderId: 'user-b',
          body: 'Miss you',
          createdAt: now,
        );

        final byId = {'m1': photoMsg, 'm2': replyMsg, 'm3': unreadPartnerMsg};
        final resolved = ChatMessageLogic.resolveReplyTarget(replyMsg, byId);
        expect(resolved?.id, 'm1');
        expect(ChatMessageLogic.replyPreviewText(resolved!), '📷 Photo');
        expect(
          ChatMessageLogic.unreadCountForPartner([
            photoMsg,
            replyMsg,
            unreadPartnerMsg,
          ], 'user-a'),
          2,
        );
      },
    );

    testWidgets(
      'CoupleChatScreen renders bubbles, reply preview, reaction, and Seen receipt',
      (tester) async {
        final session = _pairedSession();
        final now = DateTime.utc(2026, 12, 24, 15, 0);
        final m1 = CoupleMessage(
          id: 'm1',
          coupleId: 'couple-1',
          senderId: 'user-b',
          body: 'Grabbing strawberry milk on the way!',
          reactionEmoji: '❤️',
          readAt: now,
          createdAt: now.subtract(const Duration(minutes: 2)),
        );
        final m2 = CoupleMessage(
          id: 'm2',
          coupleId: 'couple-1',
          senderId: 'user-a',
          body: 'Best partner ever!',
          replyToId: 'm1',
          readAt: now,
          createdAt: now,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              coupleMessagesProvider.overrideWith(
                () => _FakeChatController([m2, m1]),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const CoupleChatScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mochi'), findsWidgets);
        expect(find.text('Grabbing strawberry milk on the way!'), findsWidgets);
        expect(find.text('Best partner ever!'), findsOneWidget);
        expect(find.text('❤️'), findsOneWidget);
        expect(find.text('Seen'), findsOneWidget);
      },
    );
  });

  testWidgets(
    'Memory double tap adds a heart once, single tap opens the preview',
    (tester) async {
      const path = 'memories/c1/photo.jpg';
      final date = DateTime(2026, 6, 21);
      final reactions = <String>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            signedMediaUrlProvider(path)
                .overrideWith((ref) async => 'https://example.org/photo.jpg'),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: Center(
                  child: SizedBox(
                    width: 320,
                    child: StatefulBuilder(
                      builder: (context, setState) => MemoryPostCard(
                        post: MemoryPost(
                          id: 'm1',
                          coupleId: 'c1',
                          authorId: 'me',
                          caption: 'Summer',
                          visibility: MemoryVisibility.public,
                          memoryDate: date,
                          createdAt: date,
                          photoPath: path,
                        ),
                        myUserId: 'me',
                        author: null,
                        comments: const [],
                        reactions: [
                          for (final emoji in reactions)
                            MemoryReaction(
                              id: 'r1',
                              userId: 'me',
                              postId: 'm1',
                              emoji: emoji,
                              createdAt: date,
                            ),
                        ],
                        onToggleReaction: (emoji) =>
                            setState(() => reactions.add(emoji)),
                        onOpenComments: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Public · Community'), findsOneWidget);
      final photo = find.byType(PhotoPreview);
      for (var tap = 0; tap < 2; tap++) {
        await tester.tap(photo);
        await tester.pump(const Duration(milliseconds: 90));
        await tester.tap(photo);
        await tester.pumpAndSettle();
        expect(reactions, ['❤️']);
        expect(find.byType(InteractiveViewer), findsNothing);
      }
      await tester.tap(photo);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.tap(find.byTooltip('Close photo'));
      await tester.pumpAndSettle();
      expect(photo, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  group('Memories Feed visibility, threading & screen', () {
    test('DearlyMediaService recognizes memories/ and chat/ storage paths', () {
      expect(
        DearlyMediaService.isCustomStoragePath('memories/c1/mem_1.jpg'),
        isTrue,
      );
      expect(
        DearlyMediaService.isCustomStoragePath('chat/c1/msg_1.jpg'),
        isTrue,
      );
      expect(DearlyMediaService.isCustomStoragePath('preset:peach'), isFalse);
    });

    test(
      'filters Our Memories vs Community and builds nested comment threads',
      () {
        final now = DateTime.utc(2026, 12, 24, 12, 0);
        final myPrivate = MemoryPost(
          id: 'p1',
          coupleId: 'couple-1',
          authorId: 'user-a',
          caption: 'Private date night',
          visibility: MemoryVisibility.private,
          memoryDate: now,
          createdAt: now,
        );
        final myPublic = MemoryPost(
          id: 'p2',
          coupleId: 'couple-1',
          authorId: 'user-b',
          caption: 'Sunset picnic',
          visibility: MemoryVisibility.public,
          memoryDate: now,
          createdAt: now.subtract(const Duration(hours: 1)),
        );
        final otherPublic = MemoryPost(
          id: 'p3',
          coupleId: 'couple-2',
          authorId: 'user-c',
          caption: 'Coffee run together',
          visibility: MemoryVisibility.public,
          memoryDate: now,
          createdAt: now.subtract(const Duration(hours: 2)),
        );

        final all = [myPrivate, myPublic, otherPublic];
        final ours = MemoryFeedLogic.filterForTab(
          posts: all,
          tab: MemoryFeedTab.ourMemories,
          coupleId: 'couple-1',
        );
        expect(ours.map((p) => p.id), ['p1']);

        final community = MemoryFeedLogic.filterForTab(
          posts: all,
          tab: MemoryFeedTab.community,
          coupleId: 'couple-1',
        );
        expect(community.map((p) => p.id), ['p2', 'p3']);

        // Nested comment threading (including reply-of-reply flattening under root)
        final c1 = MemoryComment(
          id: 'c1',
          postId: 'p2',
          authorId: 'user-a',
          body: 'Loved this sunset!',
          createdAt: now.subtract(const Duration(minutes: 10)),
        );
        final c2 = MemoryComment(
          id: 'c2',
          postId: 'p2',
          parentCommentId: 'c1',
          authorId: 'user-b',
          body: 'Same, best afternoon!',
          createdAt: now.subtract(const Duration(minutes: 5)),
        );
        final c3 = MemoryComment(
          id: 'c3',
          postId: 'p2',
          parentCommentId: 'c2',
          authorId: 'user-a',
          body: 'Let us go back next month',
          createdAt: now,
        );

        final threads = MemoryFeedLogic.buildCommentThreads([c3, c1, c2]);
        expect(threads.length, 1);
        expect(threads.first.root.id, 'c1');
        expect(threads.first.replies.map((r) => r.id), ['c2', 'c3']);
        expect(c2.canDelete(userId: 'user-a', postAuthorId: 'user-a'), isTrue);
        expect(c2.canDelete(userId: 'user-c', postAuthorId: 'user-a'), isFalse);
      },
    );

    testWidgets(
      'MemoriesScreen switches between Our Memories and Community tabs',
      (tester) async {
        final session = _pairedSession();
        final now = DateTime.utc(2026, 12, 24, 12, 0);
        final feedState = MemoriesFeedState(
          posts: [
            MemoryPost(
              id: 'p-private',
              coupleId: 'couple-1',
              authorId: 'user-a',
              caption: 'Secret cozy pancake morning',
              visibility: MemoryVisibility.private,
              memoryDate: now,
              createdAt: now,
            ),
            MemoryPost(
              id: 'p-public',
              coupleId: 'couple-2',
              authorId: 'user-c',
              caption: 'Sunny botanical garden walk',
              visibility: MemoryVisibility.public,
              memoryDate: now,
              createdAt: now.subtract(const Duration(hours: 1)),
            ),
          ],
          authorsById: const {
            'user-a': MemoryAuthor(id: 'user-a', nickname: 'Yuri'),
            'user-c': MemoryAuthor(id: 'user-c', nickname: 'Clover & Mint'),
          },
          reactionsByPost: {
            'p-private': [
              MemoryReaction(
                id: 'r1',
                postId: 'p-private',
                userId: 'user-a',
                emoji: '❤️',
                createdAt: now,
              ),
            ],
          },
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              memoriesProvider.overrideWith(
                () => _FakeMemoriesController(feedState),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const Scaffold(body: MemoriesScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Private · Just Us'), findsOneWidget);
        expect(find.text('Secret cozy pancake morning'), findsOneWidget);
        expect(find.text('Sunny botanical garden walk'), findsNothing);
        expect(find.text('Social Community'), findsOneWidget);

        await tester.tap(find.text('Social Community'));
        await tester.pumpAndSettle();

        expect(find.text('Sunny botanical garden walk'), findsOneWidget);
        expect(find.text('Secret cozy pancake morning'), findsNothing);
        expect(find.text('Clover & Mint'), findsOneWidget);
      },
    );
  });
}
