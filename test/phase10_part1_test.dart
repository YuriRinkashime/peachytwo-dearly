import 'package:dearly/core/notifications/notification_models.dart';
import 'package:dearly/core/notifications/notification_providers.dart';
import 'package:dearly/core/notifications/notification_service.dart';
import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/storage/dearly_media_service.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/profile_preview_sheet.dart';
import 'package:dearly/features/chat/domain/chat_models.dart';
import 'package:dearly/features/chat/presentation/chat_providers.dart';
import 'package:dearly/features/chat/presentation/chat_screen.dart';
import 'package:dearly/features/doodle/domain/doodle_models.dart';
import 'package:dearly/features/doodle/presentation/widgets/latest_doodle_home_card.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/presentation/widgets/live_notification_banner.dart';
import 'package:dearly/features/memories/domain/memory_models.dart';
import 'package:dearly/features/memories/presentation/widgets/memory_post_card.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/play/domain/play_models.dart';
import 'package:dearly/features/play/presentation/widgets/most_likely_view.dart';
import 'package:dearly/features/settings/domain/feedback_models.dart';
import 'package:dearly/features/settings/domain/unlink_models.dart';
import 'package:dearly/features/settings/presentation/feedback_providers.dart';
import 'package:dearly/features/settings/presentation/settings_screen.dart';
import 'package:dearly/features/settings/presentation/unlink_providers.dart';
import 'package:dearly/features/settings/presentation/widgets/feedback_report_sheet.dart';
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

class _FakeNotificationsController extends CoupleNotificationsController {
  _FakeNotificationsController(this._initial);
  final List<CoupleNotification> _initial;

  final List<String> markedReadIds = [];
  final List<List<CoupleNotificationType>> markedReadTypeBatches = [];

  @override
  Future<List<CoupleNotification>> build() async => _initial;

  @override
  Future<void> markAsRead(String id) async {
    markedReadIds.add(id);
    final current = state.asData?.value ?? const <CoupleNotification>[];
    state = AsyncData([
      for (final item in current)
        if (item.id == id) item.copyWith(isRead: true) else item,
    ]);
  }

  @override
  Future<void> markNotificationsReadByTypes(
    List<CoupleNotificationType> types,
  ) async {
    markedReadTypeBatches.add(types);
    await super.markNotificationsReadByTypes(types);
  }
}

class _FakeChatController extends CoupleMessagesController {
  _FakeChatController(this._initial);
  final List<CoupleMessage> _initial;

  @override
  Future<List<CoupleMessage>> build() async => _initial;
}

class _FakePendingUnlinkController extends PendingUnlinkController {
  @override
  Future<UnlinkRequest?> build() async => null;
}

CoupleSessionState _pairedSession() {
  final me = UserProfile(
    id: 'user-me',
    nickname: 'Yuri',
    avatarUrl: 'preset:peach',
    bio: 'Building cozy things',
    birthday: DateTime(2000, 5, 14),
    birthdayVisibility: BirthdayVisibility.private,
    onboardingCompleted: true,
    coupleId: 'couple-1',
  );
  final partner = UserProfile(
    id: 'user-partner',
    nickname: 'Yue',
    avatarUrl: 'preset:strawberry',
    bio: 'Matcha & late-night movies',
    birthday: DateTime(2001, 9, 22),
    birthdayVisibility: BirthdayVisibility.private,
    onboardingCompleted: true,
    coupleId: 'couple-1',
  );
  final couple = CoupleSpace(
    id: 'couple-1',
    partnerAId: 'user-me',
    partnerBId: 'user-partner',
    coupleType: CoupleType.dating,
    pairedAt: DateTime.utc(2026, 1, 1),
  );
  return CoupleSessionState(
    profile: me,
    couple: couple,
    partnerProfile: partner,
  );
}

CoupleNotification _sampleNotification({
  String id = 'notif-1',
  CoupleNotificationType type = CoupleNotificationType.chat,
  String title = 'Yue sent a message 💌',
  String body = 'Miss you!',
  bool isRead = false,
  Map<String, dynamic>? payload,
}) {
  return CoupleNotification(
    id: id,
    coupleId: 'couple-1',
    recipientId: 'user-me',
    senderId: 'user-partner',
    type: type,
    title: title,
    body: body,
    isRead: isRead,
    payload:
        payload ??
        switch (type) {
          CoupleNotificationType.chat => {'route': '/chat'},
          CoupleNotificationType.boop => {
            'route': '/boop',
            'sender_name': 'Yue',
          },
          CoupleNotificationType.petCare => {'route': '/pet'},
          CoupleNotificationType.capsule => {
            'route': '/goals',
            'tab': 'capsules',
          },
          CoupleNotificationType.mood => {
            'route': '/home',
            'open_partner_note': true,
          },
          _ => {'route': '/home'},
        },
    createdAt: DateTime.utc(2026, 12, 26, 10, 0),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Smart Foreground vs. Background Notifications', () {
    test(
      'Foreground strictly selects inAppBanner (never systemTray) and suppresses chat on /chat',
      () {
        final chatNotif = _sampleNotification(
          type: CoupleNotificationType.chat,
        );
        final boopNotif = _sampleNotification(
          id: 'notif-boop',
          type: CoupleNotificationType.boop,
        );

        expect(
          NotificationDeliveryPolicy.decide(
            notification: boopNotif,
            isAppInForeground: true,
            activeRoute: '/home',
            notificationsEnabled: true,
            currentUserId: 'user-me',
          ),
          IncomingNotificationChannel.inAppBanner,
        );

        expect(
          NotificationDeliveryPolicy.decide(
            notification: chatNotif,
            isAppInForeground: true,
            activeRoute: '/home',
            notificationsEnabled: true,
            currentUserId: 'user-me',
          ),
          IncomingNotificationChannel.inAppBanner,
        );

        // Chat notification while already on /chat must be fully suppressed.
        expect(
          NotificationDeliveryPolicy.decide(
            notification: chatNotif,
            isAppInForeground: true,
            activeRoute: '/chat',
            notificationsEnabled: true,
            currentUserId: 'user-me',
          ),
          IncomingNotificationChannel.suppress,
        );

        // Background allows systemTray when enabled, suppresses when disabled.
        expect(
          NotificationDeliveryPolicy.decide(
            notification: chatNotif,
            isAppInForeground: false,
            activeRoute: '/chat',
            notificationsEnabled: true,
            currentUserId: 'user-me',
          ),
          IncomingNotificationChannel.systemTray,
        );

        expect(
          NotificationDeliveryPolicy.decide(
            notification: chatNotif,
            isAppInForeground: false,
            activeRoute: '/home',
            notificationsEnabled: false,
            currentUserId: 'user-me',
          ),
          IncomingNotificationChannel.suppress,
        );
      },
    );

    test(
      'NotificationService never calls system tray show while in foreground',
      () async {
        final service = NotificationService(isAndroidOverride: true);
        service.isAppInForeground = true;
        final shown = await service.showPartnerEventNotification(
          _sampleNotification(type: CoupleNotificationType.boop),
          enabled: true,
        );
        expect(shown, isFalse);
      },
    );

    test(
      'Auto-read chat: incoming chat while foreground on /chat marks read immediately and suppresses banner',
      () async {
        final notifCtrl = _FakeNotificationsController(const []);
        final container = ProviderContainer(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_pairedSession()),
            ),
            coupleNotificationsProvider.overrideWith(() => notifCtrl),
          ],
        );
        addTearDown(container.dispose);

        await container.read(coupleSessionProvider.future);
        await container.read(coupleNotificationsProvider.future);

        container.read(isAppInForegroundProvider.notifier).setForeground(true);
        container.read(activeRouteProvider.notifier).setRoute('/chat');

        notifCtrl.handleIncomingNotification(
          _sampleNotification(
            id: 'chat-incoming',
            type: CoupleNotificationType.chat,
          ),
        );

        expect(container.read(inAppNotificationBannerProvider), isNull);
        expect(container.read(unreadNotificationCountProvider), 0);
        final list = container.read(coupleNotificationsProvider).asData!.value;
        expect(list.first.isRead, isTrue);
        expect(
          notifCtrl.markedReadTypeBatches.last,
          contains(CoupleNotificationType.chat),
        );
      },
    );

    testWidgets(
      'Tappable in-app banner marks read, dismisses, and deep-links cleanly',
      (tester) async {
        final notif = _sampleNotification(
          id: 'notif-capsule',
          type: CoupleNotificationType.capsule,
          title: 'Yue sealed a Time Capsule 💌',
          body: 'Open on our anniversary',
        );
        final notifCtrl = _FakeNotificationsController([notif]);
        NotificationRouteTarget? navigated;

        final container = ProviderContainer(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_pairedSession()),
            ),
            coupleNotificationsProvider.overrideWith(() => notifCtrl),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: LiveNotificationBanner(
                    onNavigateTarget: (target) => navigated = target,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        container.read(inAppNotificationBannerProvider.notifier).show(notif);
        await tester.pump();

        expect(find.text('Yue sealed a Time Capsule 💌'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('live-notification-banner-tap-notif-capsule')),
        );
        await tester.pumpAndSettle();

        expect(container.read(inAppNotificationBannerProvider), isNull);
        expect(notifCtrl.markedReadIds, contains('notif-capsule'));
        expect(navigated, isNotNull);
        expect(navigated!.toLocation(), '/goals?tab=capsules');
      },
    );

    for (final quality in GraphicsQuality.values) {
      testWidgets('Swipe up dismisses the $quality banner without opening it', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 800);
        addTearDown(tester.view.reset);
        final item = _sampleNotification(
          id: 'swipe',
          type: CoupleNotificationType.chat,
        );
        final notifications = _FakeNotificationsController([item]);
        final container = ProviderContainer(overrides: [
          coupleSessionProvider.overrideWith(
            () => _FakeSessionController(_pairedSession()),
          ),
          coupleNotificationsProvider.overrideWith(() => notifications),
        ]);
        addTearDown(container.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: DearlyThemeId.midnightLavender.toThemeData(
              graphicsQuality: quality,
            ),
            home: Scaffold(
              body: LiveNotificationBanner(
                onNavigateTarget: (_) => fail('Swipe must not open Chat'),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        container.read(inAppNotificationBannerProvider.notifier).show(item);
        // Mount the entry and start its post-frame flutter_animate controller.
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        final banner = find.byKey(const ValueKey('banner-dismiss-swipe'));
        final frost = tester.widget<BackdropFilter>(
          find.descendant(of: banner, matching: find.byType(BackdropFilter)),
        );
        expect(frost.enabled, quality == GraphicsQuality.high);
        expect(tester.getTopLeft(banner).dy, closeTo(10, .1));
        await tester.drag(banner, const Offset(0, -140));
        await tester.pumpAndSettle();
        expect(banner, findsNothing);
        expect(notifications.markedReadIds, isEmpty);
      });
    }

    testWidgets(
      'Opening CoupleChatScreen auto-reads unread chat notifications while keeping boops unread',
      (tester) async {
        final chatNotif = _sampleNotification(
          id: 'n-chat',
          type: CoupleNotificationType.chat,
        );
        final boopNotif = _sampleNotification(
          id: 'n-boop',
          type: CoupleNotificationType.boop,
          title: 'Yue booped you 🍑',
        );
        final notifCtrl = _FakeNotificationsController([chatNotif, boopNotif]);

        final container = ProviderContainer(
          overrides: [
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_pairedSession()),
            ),
            coupleNotificationsProvider.overrideWith(() => notifCtrl),
            coupleMessagesProvider.overrideWith(
              () => _FakeChatController(const []),
            ),
          ],
        );
        addTearDown(container.dispose);

        await container.read(coupleSessionProvider.future);
        await container.read(coupleNotificationsProvider.future);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: CoupleChatScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(container.read(unreadNotificationCountProvider), 1);
        final items = container.read(coupleNotificationsProvider).asData!.value;
        expect(items.firstWhere((n) => n.id == 'n-chat').isRead, isTrue);
        expect(items.firstWhere((n) => n.id == 'n-boop').isRead, isFalse);
      },
    );
  });

  group('Double-Tap Default Reaction across Chat, Doodle & Memories', () {
    test('DevicePreferences persists and normalizes defaultReactionEmoji', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(defaultReactionEmojiProvider), '❤️');
      await container
          .read(devicePreferencesProvider.notifier)
          .setDefaultReactionEmoji('🍑');
      expect(container.read(defaultReactionEmojiProvider), '🍑');
      expect(
        prefs.getString(DevicePreferenceKeys.defaultReactionEmoji),
        '🍑',
      );
      expect(normalizeDefaultReactionEmoji('invalid'), '❤️');
    });

    testWidgets(
      'Double-tapping text, photo, voice note, and doodle chat messages applies custom defaultReactionEmoji',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          DevicePreferenceKeys.defaultReactionEmoji: '🍑',
        });
        final prefs = await SharedPreferences.getInstance();

        final now = DateTime.utc(2026, 12, 26, 12, 0);
        final messages = [
          CoupleMessage(
            id: 'msg-text',
            coupleId: 'couple-1',
            senderId: 'user-partner',
            body: 'Good morning sunshine',
            createdAt: now.subtract(const Duration(minutes: 4)),
          ),
          CoupleMessage(
            id: 'msg-photo',
            coupleId: 'couple-1',
            senderId: 'user-partner',
            body: 'Coffee date photo',
            photoPath: 'chat/couple-1/p1.jpg',
            createdAt: now.subtract(const Duration(minutes: 3)),
          ),
          CoupleMessage(
            id: 'msg-voice',
            coupleId: 'couple-1',
            senderId: 'user-partner',
            body: '',
            audioPath: 'voice/couple-1/v1.m4a',
            audioDurationMs: 6500,
            createdAt: now.subtract(const Duration(minutes: 2)),
          ),
          CoupleMessage(
            id: 'msg-doodle',
            coupleId: 'couple-1',
            senderId: 'user-partner',
            body: 'Drew a doodle for you 🎨',
            photoPath: 'doodles/couple-1/d1.png',
            createdAt: now.subtract(const Duration(minutes: 1)),
          ),
        ];

        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            coupleSessionProvider.overrideWith(
              () => _FakeSessionController(_pairedSession()),
            ),
            coupleNotificationsProvider.overrideWith(
              () => _FakeNotificationsController(const []),
            ),
            coupleMessagesProvider.overrideWith(
              () => _FakeChatController(messages),
            ),
            signedMediaUrlProvider.overrideWith((ref, path) async => null),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 960),
                  disableAnimations: true,
                ),
                child: CoupleChatScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final id in ['msg-doodle', 'msg-voice', 'msg-photo', 'msg-text']) {
          final bubbleFinder = find.byKey(ValueKey('chat-bubble-$id'));
          await tester.ensureVisible(bubbleFinder);
          await tester.pumpAndSettle();
          await tester.tap(bubbleFinder);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(bubbleFinder);
          await tester.pumpAndSettle();

          final updated = container
              .read(coupleMessagesProvider)
              .asData!
              .value
              .firstWhere((m) => m.id == id);
          expect(
            updated.reactionEmoji,
            '🍑',
            reason: 'Expected double-tap on $id to apply custom default emoji',
          );
        }
      },
    );

    testWidgets(
      'LatestDoodleHomeCard double-tap applies defaultReactionEmoji and renders reaction badge',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          DevicePreferenceKeys.defaultReactionEmoji: '🥰',
        });
        final prefs = await SharedPreferences.getInstance();

        String? appliedEmoji;
        final doodle = CoupleDoodle(
          id: 'doodle-1',
          coupleId: 'couple-1',
          authorId: 'user-partner',
          imagePath: 'doodles/couple-1/heart.png',
          caption: 'Tiny peach heart',
          pinnedToHome: true,
          partnerReaction: '✨',
          createdAt: DateTime.utc(2026, 12, 26, 11, 0),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              signedMediaUrlProvider.overrideWith((ref, path) async => null),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: LatestDoodleHomeCard(
                    doodle: doodle,
                    myUserId: 'user-me',
                    myName: 'Yuri',
                    partnerName: 'Yue',
                    onReact: (_, emoji) async {
                      appliedEmoji = emoji;
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('doodle-reaction-badge-doodle-1')),
          findsOneWidget,
        );

        final polaroid = find.byKey(const ValueKey('doodle-polaroid-doodle-1'));
        await tester.tap(polaroid);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(polaroid);
        await tester.pumpAndSettle();

        expect(appliedEmoji, '🥰');
      },
    );

    testWidgets(
      'MemoryPostCard double-tap on photo uses defaultReactionEmoji instead of hardcoded heart',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          DevicePreferenceKeys.defaultReactionEmoji: '🔥',
        });
        final prefs = await SharedPreferences.getInstance();

        String? toggledEmoji;
        final post = MemoryPost(
          id: 'post-1',
          coupleId: 'couple-1',
          authorId: 'user-partner',
          caption: 'Sunset walk',
          photoPath: 'memories/couple-1/sunset.jpg',
          visibility: MemoryVisibility.private,
          memoryDate: DateTime(2026, 12, 20),
          createdAt: DateTime.utc(2026, 12, 20),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_pairedSession()),
              ),
              signedMediaUrlProvider.overrideWith(
                (ref, path) async => 'https://example.com/photo.jpg',
              ),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: MemoryPostCard(
                      post: post,
                      author: const MemoryAuthor(
                        id: 'user-partner',
                        nickname: 'Yue',
                        avatarUrl: 'preset:strawberry',
                      ),
                      myUserId: 'user-me',
                      comments: const [],
                      reactions: const [],
                      onToggleReaction: (emoji) => toggledEmoji = emoji,
                      onOpenComments: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final photoSemantics = find.bySemanticsLabel('Open photo');
        expect(photoSemantics, findsOneWidget);
        await tester.tap(photoSemantics);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(photoSemantics);
        await tester.pumpAndSettle();

        expect(toggledEmoji, '🔥');
      },
    );
  });

  group('ProfilePreviewSheet Birthday Privacy & Partner Actions', () {
    test('shouldShowBirthday enforces strict self / partner / public rules', () {
      final bday = DateTime(2000, 6, 15);
      expect(
        ProfilePreviewData.shouldShowBirthday(
          birthday: bday,
          isSelf: true,
          isPartner: false,
          birthdayVisibility: BirthdayVisibility.private,
        ),
        isTrue,
      );
      expect(
        ProfilePreviewData.shouldShowBirthday(
          birthday: bday,
          isSelf: false,
          isPartner: true,
          birthdayVisibility: BirthdayVisibility.private,
        ),
        isTrue,
      );
      expect(
        ProfilePreviewData.shouldShowBirthday(
          birthday: bday,
          isSelf: false,
          isPartner: false,
          birthdayVisibility: BirthdayVisibility.private,
        ),
        isFalse,
      );
      expect(
        ProfilePreviewData.shouldShowBirthday(
          birthday: bday,
          isSelf: false,
          isPartner: false,
          birthdayVisibility: BirthdayVisibility.public,
        ),
        isTrue,
      );
      expect(
        ProfilePreviewData.shouldShowBirthday(
          birthday: null,
          isSelf: true,
          isPartner: true,
          birthdayVisibility: BirthdayVisibility.public,
        ),
        isFalse,
      );
    });

    testWidgets(
      'ProfilePreviewSheet hides private birthday for Community member and shows mood + Chat/Boop for Partner',
      (tester) async {
        // 1) Community member with PRIVATE birthday -> hidden
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: Scaffold(
                body: ProfilePreviewSheet(
                  data: ProfilePreviewData(
                    userId: 'other-user',
                    nickname: 'MochiPal',
                    bio: 'Loves boba',
                    birthday: DateTime(1999, 3, 10),
                    birthdayVisibility: BirthdayVisibility.private,
                    isSelf: false,
                    isPartner: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('MochiPal'), findsOneWidget);
        expect(find.text('Loves boba'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('profile-preview-birthday')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('profile-preview-chat-btn')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('profile-preview-boop-btn')),
          findsNothing,
        );

        // 2) Partner with PRIVATE birthday + active mood -> shows birthday, mood, Chat & Boop
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: Scaffold(
                body: ProfilePreviewSheet(
                  data: ProfilePreviewData(
                    userId: 'user-partner',
                    nickname: 'Yue',
                    bio: 'Matcha & late-night movies',
                    birthday: DateTime(2001, 9, 22),
                    birthdayVisibility: BirthdayVisibility.private,
                    isSelf: false,
                    isPartner: true,
                    partnerStatus: PartnerStatus(
                      coupleId: 'couple-1',
                      userId: 'user-partner',
                      moodEmoji: '🥰',
                      moodLabel: 'Cozy',
                      statusNote: 'Thinking of you',
                      updatedAt: DateTime.now().toUtc(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('profile-preview-birthday')),
          findsOneWidget,
        );
        expect(find.text('Sep 22, 2001'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('profile-preview-mood')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('profile-preview-chat-btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('profile-preview-boop-btn')),
          findsOneWidget,
        );
      },
    );
  });

  group('Most Likely Answered vs Unanswered Separation', () {
    testWidgets(
      'Separates open rounds under Unanswered and revealed rounds under Answered',
      (tester) async {
        final now = DateTime.utc(2026, 12, 26, 12, 0);
        final openRound = LikelyRound(
          id: 'r-open',
          coupleId: 'couple-1',
          promptText: 'Who’s more likely to adopt a stray kitten?',
          createdAt: now,
        );
        final answeredRound = LikelyRound(
          id: 'r-done',
          coupleId: 'couple-1',
          promptText: 'Who’s more likely to burn toast?',
          bothVotedAt: now.subtract(const Duration(hours: 1)),
          createdAt: now.subtract(const Duration(hours: 2)),
          votes: [
            LikelyVote(
              id: 'v1',
              roundId: 'r-done',
              coupleId: 'couple-1',
              voterId: 'user-me',
              pickedUserId: 'user-partner',
              votedAt: now,
            ),
            LikelyVote(
              id: 'v2',
              roundId: 'r-done',
              coupleId: 'couple-1',
              voterId: 'user-partner',
              pickedUserId: 'user-partner',
              votedAt: now,
            ),
          ],
        );

        final split = partitionLikelyRounds([openRound, answeredRound]);
        expect(split.unanswered.map((r) => r.id), ['r-open']);
        expect(split.answered.map((r) => r.id), ['r-done']);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: CustomScrollView(
                    slivers: [
                      MostLikelyView(
                        rounds: [openRound, answeredRound],
                        myUserId: 'user-me',
                        partnerUserId: 'user-partner',
                        myName: 'Yuri',
                        partnerName: 'Yue',
                        myAvatarEmoji: '🍑',
                        partnerAvatarEmoji: '🍓',
                        onCreatePresetRound: () async {},
                        onCreateCustomRound: (_) async {},
                        onSubmitVote: (_, {pickedUserId, isNobody = false}) async {},
                        onDeleteRound: (_) async {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Unanswered (1)'), findsOneWidget);
        expect(find.text('Answered (1)'), findsOneWidget);
        expect(
          find.text('Who’s more likely to adopt a stray kitten?'),
          findsOneWidget,
        );
        expect(
          find.text('Who’s more likely to burn toast?'),
          findsNothing,
        );

        await tester.tap(find.text('Answered (1)'));
        await tester.pumpAndSettle();

        expect(
          find.text('Who’s more likely to burn toast?'),
          findsOneWidget,
        );
        expect(
          find.text('Who’s more likely to adopt a stray kitten?'),
          findsNothing,
        );
      },
    );
  });

  group('Developer-Only Feedback & Validation', () {
    test('FeedbackDraftValidator enforces subject & message limits', () {
      expect(FeedbackDraftValidator.validateSubject(''), isNotNull);
      expect(FeedbackDraftValidator.validateSubject('x' * 101), isNotNull);
      expect(FeedbackDraftValidator.validateSubject('Chat crash'), isNull);

      expect(FeedbackDraftValidator.validateMessage(''), isNotNull);
      expect(FeedbackDraftValidator.validateMessage('abc'), isNotNull);
      expect(FeedbackDraftValidator.validateMessage('x' * 1501), isNotNull);
      expect(
        FeedbackDraftValidator.validateMessage('Steps to reproduce this bug.'),
        isNull,
      );
    });

    testWidgets(
      'FeedbackReportSheet validates empty fields and submits with auto-attached metadata',
      (tester) async {
        FeedbackCategory? submittedCategory;
        String? submittedSubject;
        String? submittedMessage;
        String? submittedDeviceInfo;

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: Scaffold(
                  body: FeedbackReportSheet(
                    onSubmit:
                        ({
                          required category,
                          required subject,
                          required message,
                          required appVersion,
                          required deviceInfo,
                        }) async {
                          submittedCategory = category;
                          submittedSubject = subject;
                          submittedMessage = message;
                          submittedDeviceInfo = deviceInfo;
                        },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Empty submission shows validation messages.
        await tester.tap(find.byKey(const ValueKey('feedback-submit-button')));
        await tester.pumpAndSettle();
        expect(find.text('Please add a short subject.'), findsOneWidget);
        expect(find.text('Please tell us a few details.'), findsOneWidget);
        expect(submittedSubject, isNull);

        // Select Suggestion, enter valid fields, and submit.
        await tester.tap(
          find.byKey(const ValueKey('feedback-category-suggestion')),
        );
        await tester.enterText(
          find.byKey(const ValueKey('feedback-subject-field')),
          'Custom pet hats',
        );
        await tester.enterText(
          find.byKey(const ValueKey('feedback-message-field')),
          'Would love a cute strawberry hat for Mochi!',
        );
        await tester.tap(find.byKey(const ValueKey('feedback-submit-button')));
        await tester.pumpAndSettle();

        expect(submittedCategory, FeedbackCategory.suggestion);
        expect(submittedSubject, 'Custom pet hats');
        expect(
          submittedMessage,
          'Would love a cute strawberry hat for Mochi!',
        );
        expect(submittedDeviceInfo, contains('Theme:'));
        expect(submittedDeviceInfo, contains('Graphics:'));
      },
    );

    testWidgets(
      'SettingsScreen hides Developer Feedback Inbox for non-developers and shows it for developer',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        // Non-developer user
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('settings-non-dev'),
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_pairedSession()),
              ),
              pendingUnlinkProvider.overrideWith(
                () => _FakePendingUnlinkController(),
              ),
              isAppDeveloperProvider.overrideWith((ref) async => false),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: SettingsScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final listScrollable = find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Feedback & Bug Reports'),
          350,
          scrollable: listScrollable,
          maxScrolls: 20,
        );
        await tester.pumpAndSettle();

        expect(find.text('Feedback & Bug Reports'), findsOneWidget);
        expect(find.text('Developer Feedback Inbox'), findsNothing);

        // Developer account
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('settings-dev'),
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(_pairedSession()),
              ),
              pendingUnlinkProvider.overrideWith(
                () => _FakePendingUnlinkController(),
              ),
              isAppDeveloperProvider.overrideWith((ref) async => true),
            ],
            child: MaterialApp(
              theme: DearlyThemeId.strawberryMilk.toThemeData(),
              home: const MediaQuery(
                data: MediaQueryData(
                  size: Size(390, 844),
                  disableAnimations: true,
                ),
                child: SettingsScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Developer Feedback Inbox'),
          350,
          scrollable: listScrollable,
          maxScrolls: 20,
        );
        await tester.pumpAndSettle();

        expect(find.text('Feedback & Bug Reports'), findsOneWidget);
        expect(find.text('Developer Feedback Inbox'), findsOneWidget);
      },
    );

    test('CouplePet parses Pet 3.0 fields and 4 new outfits cleanly', () {
      final pet = CouplePet.fromJson({
        'couple_id': 'couple-1',
        'species': 'peach_cat',
        'name': 'Mochi',
        'xp': 140,
        'stage': 'companion',
        'treats': 12,
        'hunger': 90,
        'happiness': 95,
        'energy': 85,
        'accessory': 'strawberry_hat',
        'owned_accessories': ['flower_crown', 'strawberry_hat'],
        'minigame_high_score': 24,
        'minigame_last_played_at': '2026-12-26T10:00:00Z',
        'unlocked_badges': ['first_friend', 'gamer_20'],
        'daily_wish_date': '2026-12-26',
        'completed_wishes': ['pet_cuddle'],
        'updated_at': '2026-12-26T10:00:00Z',
      });

      expect(pet.accessory, PetAccessory.strawberryHat);
      expect(pet.minigameHighScore, 24);
      expect(pet.unlockedBadges, ['first_friend', 'gamer_20']);
      expect(pet.completedWishes, ['pet_cuddle']);
      expect(
        PetAccessory.strawberryHat.isUnlockedFor(
          pet.xp,
          ownedAccessories: pet.ownedAccessories,
        ),
        isTrue,
      );
      expect(
        PetAccessory.cozyHoodie.isUnlockedFor(
          pet.xp,
          ownedAccessories: pet.ownedAccessories,
        ),
        isFalse,
      );
    });
  });
}
