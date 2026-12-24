import 'dart:convert';

import 'package:dearly/core/notifications/notification_inbox_sheet.dart';
import 'package:dearly/core/notifications/notification_models.dart';
import 'package:dearly/core/notifications/notification_providers.dart';
import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/dismissible_tip_banner.dart';
import 'package:dearly/features/chat/data/chat_repository.dart';
import 'package:dearly/features/chat/domain/chat_models.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/presentation/boop_received_screen.dart';
import 'package:dearly/features/home/presentation/widgets/mood_status_section.dart';
import 'package:dearly/features/memories/community_screen.dart';
import 'package:dearly/features/memories/data/memories_repository.dart';
import 'package:dearly/features/memories/domain/memory_models.dart';
import 'package:dearly/features/memories/memories_screen.dart';
import 'package:dearly/features/memories/presentation/memories_providers.dart';
import 'package:dearly/features/monthsary/domain/monthsary_models.dart';
import 'package:dearly/features/monthsary/presentation/monthsary_hub_screen.dart';
import 'package:dearly/features/monthsary/presentation/monthsary_providers.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/onboarding/presentation/onboarding_wizard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _FakeNotificationsController extends CoupleNotificationsController {
  _FakeNotificationsController(this._initial);
  final List<CoupleNotification> _initial;
  int clearReadCalls = 0;

  @override
  Future<List<CoupleNotification>> build() async => _initial;

  @override
  Future<int> clearReadNotifications() async {
    clearReadCalls++;
    final current = state.asData?.value ?? const <CoupleNotification>[];
    final removed = current.where((n) => n.isRead).length;
    state = AsyncData(current.where((n) => !n.isRead).toList());
    return removed;
  }
}

class _FakeMonthsaryEntries extends MonthsaryEntriesController {
  _FakeMonthsaryEntries(this._entries);
  final List<MonthsaryEntry> _entries;

  @override
  Future<List<MonthsaryEntry>> build() async => _entries;
}

class _FakeMonthsaryItems extends MonthsaryItemsController {
  _FakeMonthsaryItems(this._items);
  final List<MonthsaryItem> _items;

  @override
  Future<List<MonthsaryItem>> build() async => _items;
}

CoupleSessionState _pairedSession() {
  return CoupleSessionState(
    profile: const UserProfile(
      id: 'user-a',
      nickname: 'Yuri',
      avatarUrl: 'preset:peach',
      coupleId: 'couple-1',
      onboardingCompleted: true,
    ),
    partnerProfile: const UserProfile(
      id: 'user-b',
      nickname: 'Mochi',
      bio: 'Always down for iced matcha',
      avatarUrl: 'preset:bunny',
      coupleId: 'couple-1',
      onboardingCompleted: true,
    ),
    couple: CoupleSpace(
      id: 'couple-1',
      partnerAId: 'user-a',
      partnerBId: 'user-b',
      coupleType: CoupleType.dating,
      anniversaryDate: DateTime(2026, 1, 15),
      celebrateMonthsary: true,
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('1. Chat & Comment repository serialization', () {
    test('ChatRepository builds clean payloads for text, photo, reply, shared post & quoted note', () {
      final basic = ChatRepository.buildSendMessagePayload(
        coupleId: 'c1',
        senderId: 'u1',
        body: '  Hello love  ',
      );
      expect(basic, {
        'couple_id': 'c1',
        'sender_id': 'u1',
        'body': 'Hello love',
      });
      expect(basic.containsKey('photo_path'), isFalse);
      expect(basic.containsKey('reply_to_id'), isFalse);
      expect(basic.containsKey('shared_post_id'), isFalse);
      expect(basic.containsKey('quoted_note_text'), isFalse);

      final rich = ChatRepository.buildSendMessagePayload(
        coupleId: 'c1',
        senderId: 'u1',
        body: '',
        photoPath: 'chat/c1/p1.jpg',
        replyToId: 'msg-1',
        sharedPostId: 'post-9',
        quotedNoteText: 'a' * 250,
      );
      expect(rich['photo_path'], 'chat/c1/p1.jpg');
      expect(rich['reply_to_id'], 'msg-1');
      expect(rich['shared_post_id'], 'post-9');
      expect((rich['quoted_note_text'] as String).length, 200);

      expect(
        ChatMessageLogic.isValidDraft(body: '', sharedPostId: 'post-9'),
        isTrue,
      );
    });

    test('MemoriesRepository builds clean payloads for private vs public posts and comments', () {
      final privatePayload = MemoriesRepository.buildCreatePostPayload(
        coupleId: 'c1',
        authorId: 'u1',
        caption: 'Just us',
        visibility: MemoryVisibility.private,
        category: CommunityCategory.funny,
        memoryDate: DateTime(2026, 6, 1),
      );
      expect(privatePayload['visibility'], 'private');
      // Private posts always default to moments, never tagged with community categories.
      expect(privatePayload['category'], 'moments');

      final publicPayload = MemoriesRepository.buildCreatePostPayload(
        coupleId: 'c1',
        authorId: 'u1',
        caption: 'Sunset date',
        photoPath: 'memories/c1/m1.jpg',
        visibility: MemoryVisibility.public,
        category: CommunityCategory.dates,
        memoryDate: DateTime(2026, 6, 1),
      );
      expect(publicPayload['visibility'], 'public');
      expect(publicPayload['category'], 'dates');
      expect(publicPayload['photo_path'], 'memories/c1/m1.jpg');

      final topComment = MemoriesRepository.buildAddCommentPayload(
        postId: 'p1',
        authorId: 'u1',
        body: '  Cute!  ',
      );
      expect(topComment, {'post_id': 'p1', 'author_id': 'u1', 'body': 'Cute!'});
      expect(topComment.containsKey('parent_comment_id'), isFalse);

      final replyComment = MemoriesRepository.buildAddCommentPayload(
        postId: 'p1',
        authorId: 'u2',
        body: 'Thank you!',
        parentCommentId: 'cm-1',
      );
      expect(replyComment['parent_comment_id'], 'cm-1');
    });
  });

  group('2. Strict Private Memories vs Social Community filtering & sorting', () {
    test(
      'separates private vs public posts and filters/sorts Community correctly',
      () {
        final t1 = DateTime.utc(2026, 12, 24, 10, 0);
        final t2 = DateTime.utc(2026, 12, 24, 11, 0);
        final t3 = DateTime.utc(2026, 12, 24, 12, 0);

        final pPrivate = MemoryPost(
          id: 'p-priv',
          coupleId: 'couple-1',
          authorId: 'user-a',
          caption: 'Private note',
          visibility: MemoryVisibility.private,
          memoryDate: t3,
          createdAt: t3,
        );
        final pPublicDate = MemoryPost(
          id: 'p-date',
          coupleId: 'couple-1',
          authorId: 'user-a',
          caption: 'Ice cream date',
          visibility: MemoryVisibility.public,
          category: CommunityCategory.dates,
          memoryDate: t1,
          createdAt: t1,
        );
        final pPublicFunny = MemoryPost(
          id: 'p-funny',
          coupleId: 'couple-2',
          authorId: 'user-c',
          caption: 'Burnt pancakes',
          visibility: MemoryVisibility.public,
          category: CommunityCategory.funny,
          memoryDate: t2,
          createdAt: t2,
        );

        final all = [pPrivate, pPublicDate, pPublicFunny];

        final privOnly = MemoryFeedLogic.filterPrivateMemories(
          posts: all,
          coupleId: 'couple-1',
        );
        expect(privOnly.map((p) => p.id), ['p-priv']);

        final allCommunity = MemoryFeedLogic.filterCommunityPosts(posts: all);
        expect(allCommunity.map((p) => p.id), ['p-funny', 'p-date']);

        final datesOnly = MemoryFeedLogic.filterCommunityPosts(
          posts: all,
          category: CommunityCategory.dates,
        );
        expect(datesOnly.map((p) => p.id), ['p-date']);

        final mostLoved = MemoryFeedLogic.filterCommunityPosts(
          posts: all,
          sort: CommunitySort.mostLoved,
          reactionsByPost: {
            'p-date': [
              MemoryReaction(
                id: 'r1',
                postId: 'p-date',
                userId: 'u1',
                emoji: '❤️',
                createdAt: t1,
              ),
              MemoryReaction(
                id: 'r2',
                postId: 'p-date',
                userId: 'u2',
                emoji: '🔥',
                createdAt: t1,
              ),
            ],
          },
        );
        expect(mostLoved.map((p) => p.id), ['p-date', 'p-funny']);
      },
    );

    testWidgets(
      'MemoriesScreen shows ONLY private posts and CommunityScreen shows ONLY public posts with filters',
      (tester) async {
        final now = DateTime.utc(2026, 12, 24, 12, 0);
        final feed = MemoriesFeedState(
          posts: [
            MemoryPost(
              id: 'p-priv',
              coupleId: 'couple-1',
              authorId: 'user-a',
              caption: 'Our secret midnight walk',
              visibility: MemoryVisibility.private,
              memoryDate: now,
              createdAt: now,
            ),
            MemoryPost(
              id: 'p-pub',
              coupleId: 'couple-1',
              authorId: 'user-a',
              caption: 'Botanical garden picnic',
              visibility: MemoryVisibility.public,
              category: CommunityCategory.dates,
              memoryDate: now,
              createdAt: now.subtract(const Duration(minutes: 5)),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_pairedSession()),
              ),
              memoriesProvider.overrideWith(
                () => _FakeMemoriesController(feed),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const Scaffold(body: MemoriesScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Our secret midnight walk'), findsOneWidget);
        expect(find.text('Botanical garden picnic'), findsNothing);
        expect(find.text('Social Community'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_pairedSession()),
              ),
              memoriesProvider.overrideWith(
                () => _FakeMemoriesController(feed),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const CommunityScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Botanical garden picnic'), findsOneWidget);
        expect(find.text('Our secret midnight walk'), findsNothing);

        await tester.ensureVisible(find.text('😂 Funny'));
        await tester.tap(find.text('😂 Funny'));
        await tester.pumpAndSettle();
        expect(find.text('Botanical garden picnic'), findsNothing);
        expect(find.text('No Funny posts yet'), findsOneWidget);
      },
    );
  });

  group('3. Deep-link payload routing, /boop screen & Clear Read', () {
    test('serializes and parses boop, chat, private comment, and community comment payloads', () {
      final now = DateTime.utc(2026, 12, 24, 15, 0);
      final boopNotif = CoupleNotification(
        id: 'n1',
        coupleId: 'c1',
        recipientId: 'u1',
        senderId: 'u2',
        type: CoupleNotificationType.boop,
        title: 'Mochi booped you! 🍑',
        body: 'Miss you!',
        payload: {
          'route': '/boop',
          'sender_name': 'Mochi',
          'message': 'Miss you!',
          'sent_at': now.toIso8601String(),
        },
        createdAt: now,
      );

      final rawBoop = NotificationDeepLink.serializePayload(boopNotif);
      final parsedBoop = NotificationDeepLink.parsePayload(rawBoop);
      expect(parsedBoop?.route, '/boop');
      expect(parsedBoop?.senderName, 'Mochi');
      expect(parsedBoop?.toLocation(), contains('/boop?'));
      expect(parsedBoop?.toLocation(), contains('sender=Mochi'));

      final parsedChat = NotificationDeepLink.parsePayload(
        jsonEncode({'type': 'chat', 'route': '/chat', 'message_id': 'm-123'}),
      );
      expect(parsedChat?.route, '/chat');
      expect(parsedChat?.toLocation(), '/chat');

      final parsedCommunityComment = NotificationDeepLink.parsePayload(
        jsonEncode({
          'type': 'comment',
          'route': '/community',
          'post_id': 'post-7',
          'comment_id': 'cm-42',
          'visibility': 'public',
        }),
      );
      expect(parsedCommunityComment?.route, '/community');
      expect(
        parsedCommunityComment?.toLocation(),
        '/community?postId=post-7&commentId=cm-42',
      );

      final parsedPrivateComment = NotificationDeepLink.parsePayload(
        jsonEncode({
          'type': 'comment',
          'route': '/memories',
          'post_id': 'post-3',
          'comment_id': 'cm-9',
          'visibility': 'private',
        }),
      );
      expect(parsedPrivateComment?.route, '/memories');
      expect(
        parsedPrivateComment?.toLocation(),
        '/memories?postId=post-3&commentId=cm-9',
      );
    });

    testWidgets(
      'BoopReceivedScreen displays partner boop message and quick actions',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_pairedSession()),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const BoopReceivedScreen(
                senderName: 'Mochi',
                message: 'Thinking of you right now!',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mochi has booped you!'), findsOneWidget);
        expect(find.text('“Thinking of you right now!”'), findsOneWidget);
        expect(find.text('Boop Back'), findsOneWidget);
        expect(find.text('Reply in Chat'), findsOneWidget);
      },
    );

    testWidgets('NotificationInboxSheet Clear Read removes only read items', (
      tester,
    ) async {
      final now = DateTime.utc(2026, 12, 24, 15, 0);
      final fake = _FakeNotificationsController([
        CoupleNotification(
          id: 'n-unread',
          coupleId: 'c1',
          recipientId: 'u1',
          type: CoupleNotificationType.chat,
          title: 'Unread chat',
          body: 'Hey!',
          isRead: false,
          createdAt: now,
        ),
        CoupleNotification(
          id: 'n-read',
          coupleId: 'c1',
          recipientId: 'u1',
          type: CoupleNotificationType.boop,
          title: 'Old boop',
          body: 'Boop!',
          isRead: true,
          createdAt: now.subtract(const Duration(hours: 1)),
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [coupleNotificationsProvider.overrideWith(() => fake)],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const Scaffold(body: NotificationInboxSheet()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unread chat'), findsOneWidget);
      expect(find.text('Old boop'), findsOneWidget);
      expect(find.text('Clear Read'), findsOneWidget);

      await tester.tap(find.text('Clear Read'));
      await tester.pumpAndSettle();

      expect(fake.clearReadCalls, 1);
      expect(find.text('Unread chat'), findsOneWidget);
      expect(find.text('Old boop'), findsNothing);
    });
  });

  group('4. 30-char Custom Mood validation & Partner Note Sheet', () {
    test('MoodPreset.validateCustomMood enforces 1..30 characters', () {
      expect(MoodPreset.validateCustomMood(''), isNotNull);
      expect(MoodPreset.validateCustomMood('   '), isNotNull);
      expect(MoodPreset.validateCustomMood('a' * 30), isNull);
      expect(MoodPreset.validateCustomMood('a' * 31), isNotNull);
    });

    testWidgets(
      'MoodStatusSection supports Custom mood with X/30 counter and Partner Note Sheet',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        MoodPreset? savedMood;
        String? reactedEmoji;
        String? repliedText;
        String? repliedQuote;

        final partnerStatus = PartnerStatus(
          userId: 'user-b',
          coupleId: 'couple-1',
          moodEmoji: '☕',
          moodLabel: 'Craving coffee',
          statusNote: 'Need iced oat latte ASAP',
          updatedAt: DateTime.now().toUtc(),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: Scaffold(
              body: SingleChildScrollView(
                child: MoodStatusSection(
                  myName: 'Yuri',
                  partnerName: 'Mochi',
                  myAvatar: AvatarPreset.presets.first,
                  partnerAvatar: AvatarPreset.presets[2],
                  partnerBio: 'Matcha enthusiast',
                  myStatus: null,
                  partnerStatus: partnerStatus,
                  onUpdateMyStatus: (mood, note) async {
                    savedMood = mood;
                  },
                  onReactToPartnerStatus: (_, emoji) async {
                    reactedEmoji = emoji;
                  },
                  onReplyToPartnerNote: (reply, quote) async {
                    repliedText = reply;
                    repliedQuote = quote;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open Custom mood picker
        await tester.tap(find.text('Set mood'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Custom ✏️'));
        await tester.pumpAndSettle();

        expect(find.text('0/30'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Custom mood'),
          'Baking cookies',
        );
        await tester.pump();
        expect(find.text('14/30'), findsOneWidget);
        await tester.ensureVisible(find.text('Share Mood'));
        await tester.tap(find.text('Share Mood'));
        await tester.pumpAndSettle();
        expect(savedMood?.label, 'Baking cookies');

        // Tap partner tile to open Partner Note Sheet
        await tester.tap(find.text('Mochi'));
        await tester.pumpAndSettle();
        expect(find.text('Matcha enthusiast'), findsOneWidget);
        expect(find.text('“Need iced oat latte ASAP”'), findsNWidgets(2));

        await tester.tap(find.text('🥺'));
        await tester.pumpAndSettle();
        expect(reactedEmoji, '🥺');

        await tester.enterText(
          find.byType(TextField),
          'Bringing you one on my way!',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pumpAndSettle();
        expect(repliedText, 'Bringing you one on my way!');
        expect(repliedQuote, 'Need iced oat latte ASAP');
      },
    );
  });

  group('5. Monthsary ascending sort & flexible gift types', () {
    test('MonthsaryMath.buildMonthSelectorOrder sorts ascending and MonthsaryItemType covers all gift types', () {
      expect(MonthsaryMath.buildMonthSelectorOrder(4), [1, 2, 3, 4]);
      expect(MonthsaryItemType.fromDbValue('gift_link').isGift, isTrue);
      expect(MonthsaryItemType.fromDbValue('gift_card').isGift, isTrue);
      expect(MonthsaryItemType.fromDbValue('gift_photo').isGift, isTrue);
      expect(MonthsaryItemType.fromDbValue('gift_note').isGift, isTrue);
      expect(MonthsaryItemType.fromDbValue('proof_photo').isGift, isFalse);
      expect(MonthsaryItemType.fromDbValue('todo').isGift, isFalse);
    });

    testWidgets(
      'MonthsaryHubScreen displays ascending Month pills and Gifts & Surprises section',
      (tester) async {
        final now = DateTime.now();
        final anniv = DateTime(now.year, now.month - 2, now.day);
        final session = CoupleSessionState(
          profile: const UserProfile(id: 'u1', coupleId: 'c1'),
          couple: CoupleSpace(
            id: 'c1',
            partnerAId: 'u1',
            partnerBId: 'u2',
            coupleType: CoupleType.dating,
            anniversaryDate: anniv,
            celebrateMonthsary: true,
          ),
        );
        final entry = MonthsaryEntry(
          id: 'e1',
          coupleId: 'c1',
          monthNumber: MonthsaryMath.nextMonthsary(anniv).monthNumber,
          targetDate: now,
          createdAt: now,
          updatedAt: now,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              monthsaryEntriesProvider.overrideWith(
                () => _FakeMonthsaryEntries([entry]),
              ),
              monthsaryItemsProvider.overrideWith(
                () => _FakeMonthsaryItems([
                  MonthsaryItem(
                    id: 'g1',
                    entryId: 'e1',
                    coupleId: 'c1',
                    itemType: MonthsaryItemType.giftCard,
                    title: 'Matcha Voucher',
                    note: 'CODE-123',
                    createdAt: now,
                  ),
                  MonthsaryItem(
                    id: 'g2',
                    entryId: 'e1',
                    coupleId: 'c1',
                    itemType: MonthsaryItemType.giftNote,
                    title: 'Dinner Coupon',
                    note: 'Redeemable anytime!',
                    createdAt: now,
                  ),
                ]),
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const MonthsaryHubScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Month 1 pill should be to the left of Month 2 pill (ascending)
        final m1 = find.textContaining('Month 1');
        final m2 = find.textContaining('Month 2');
        expect(m1, findsOneWidget);
        expect(m2, findsOneWidget);
        expect(tester.getCenter(m1).dx, lessThan(tester.getCenter(m2).dx));

        expect(find.text('Gifts & Surprises'), findsOneWidget);
        expect(find.text('Matcha Voucher'), findsOneWidget);
        expect(find.text('Dinner Coupon'), findsOneWidget);
      },
    );
  });

  group('6. Dismissible hints persistence & Solo Setup Wizard', () {
    testWidgets(
      'DismissibleTipBanner persists dismissal in SharedPreferences and resets via resetAllTips',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const Scaffold(
                body: DismissibleTipBanner(
                  tipId: 'test_tip_1',
                  text: 'Helpful tip message',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Helpful tip message'), findsOneWidget);
        await tester.tap(find.byTooltip('Dismiss tip'));
        await tester.pumpAndSettle();

        expect(find.text('Helpful tip message'), findsNothing);
        expect(
          prefs.getStringList(DevicePreferenceKeys.dismissedTips),
          contains('test_tip_1'),
        );

        // Reset all tips -> tip reappears in a fresh container
        final container = ProviderContainer(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        );
        addTearDown(container.dispose);
        await container.read(devicePreferencesProvider.notifier).resetAllTips();
        expect(
          container
              .read(devicePreferencesProvider)
              .isTipDismissed('test_tip_1'),
          isFalse,
        );
      },
    );

    testWidgets(
      'Solo-ready OnboardingWizardScreen includes Bio, Ultra graphics, and Nudges & Privacy PIN step',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();

        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(
                graphicsQuality: GraphicsQuality.lite,
              ),
              home: const MediaQuery(
                data: MediaQueryData(disableAnimations: true),
                child: OnboardingWizardScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Step 0: Profile with Nickname + Bio
        await tester.enterText(
          find.byKey(const ValueKey('onboarding-nickname')),
          'Peachy',
        );
        await tester.enterText(
          find.byKey(const ValueKey('onboarding-bio')),
          'Cozy tea & sunset walks',
        );
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Step 1: Theme
        expect(find.text('Pick your vibe'), findsOneWidget);
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Step 2: Visuals (Lite / Balanced / Ultra)
        expect(find.text('High / Ultra'), findsOneWidget);
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Step 3: Notifications & Privacy PIN
        expect(find.text('Nudges & Privacy'), findsOneWidget);
        expect(find.text('4-Digit Privacy PIN (optional)'), findsOneWidget);
        await tester.ensureVisible(find.text('Continue'));
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();

        // Step 4: Story
        expect(find.text('Your story together'), findsOneWidget);
        expect(find.text('Save & Pair Up'), findsOneWidget);
      },
    );
  });
}
