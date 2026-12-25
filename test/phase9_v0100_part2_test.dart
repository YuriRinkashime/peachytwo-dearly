import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dearly/core/notifications/notification_models.dart';
import 'package:dearly/core/notifications/sweet_nudge_scheduler.dart';
import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/storage/dearly_media_service.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/features/chat/domain/chat_models.dart';
import 'package:dearly/features/chat/presentation/chat_providers.dart';
import 'package:dearly/features/chat/presentation/chat_screen.dart';
import 'package:dearly/features/doodle/domain/doodle_models.dart';
import 'package:dearly/features/doodle/presentation/widgets/doodle_pad_sheet.dart';
import 'package:dearly/features/doodle/presentation/widgets/latest_doodle_home_card.dart';
import 'package:dearly/features/goals/domain/goals_models.dart';
import 'package:dearly/features/goals/goals_screen.dart';
import 'package:dearly/features/goals/presentation/goals_providers.dart';

class _StubBucketItemsController extends BucketItemsController {
  _StubBucketItemsController(this._items);
  final List<BucketItem> _items;

  @override
  Future<List<BucketItem>> build() async => _items;
}

class _StubSavingsJarsController extends SavingsJarsController {
  _StubSavingsJarsController(this._state);
  final SavingsHubState _state;

  @override
  Future<SavingsHubState> build() async => _state;
}

class _StubTimeCapsulesController extends TimeCapsulesController {
  _StubTimeCapsulesController(this._capsules);
  final List<TimeCapsule> _capsules;

  @override
  Future<List<TimeCapsule>> build() async => _capsules;
}

class _StubChatMessagesController extends CoupleMessagesController {
  @override
  Future<List<CoupleMessage>> build() async => const [];
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // ---------------------------------------------------------------------------
  // 1. Storage Paths & Notification Deep-Links
  // ---------------------------------------------------------------------------
  group('Media paths & doodle/capsule notification deep-links', () {
    test('DearlyMediaService accepts goals/, capsules/, and doodles/ paths', () {
      expect(
        DearlyMediaService.isCustomStoragePath('goals/c1/proof_123.jpg'),
        isTrue,
      );
      expect(
        DearlyMediaService.isCustomStoragePath('capsules/c1/cap_123.jpg'),
        isTrue,
      );
      expect(
        DearlyMediaService.isCustomStoragePath('doodles/c1/doodle_123.png'),
        isTrue,
      );
      expect(
        DearlyMediaService.isCustomStoragePath('unknown/c1/file.png'),
        isFalse,
      );
    });

    test('doodle & capsule notifications resolve expected routes', () {
      final now = DateTime.utc(2026, 12, 26);

      final chatDoodle = CoupleNotification(
        id: 'n1',
        coupleId: 'c1',
        recipientId: 'u2',
        senderId: 'u1',
        type: CoupleNotificationType.doodle,
        title: 'Yuri drew a doodle for you 🎨',
        body: 'Sent in Chat!',
        payload: const {'sent_to_chat': true, 'pinned_to_home': false},
        createdAt: now,
      );
      expect(
        NotificationDeepLink.fromNotification(chatDoodle)?.toLocation(),
        equals('/chat'),
      );

      final homeDoodle = CoupleNotification(
        id: 'n2',
        coupleId: 'c1',
        recipientId: 'u2',
        senderId: 'u1',
        type: CoupleNotificationType.doodle,
        title: 'Yuri drew a doodle for you 🎨',
        body: 'Pinned to Home!',
        payload: const {'sent_to_chat': false, 'pinned_to_home': true},
        createdAt: now,
      );
      expect(
        NotificationDeepLink.fromNotification(homeDoodle)?.toLocation(),
        equals('/home'),
      );

      final capsule = CoupleNotification(
        id: 'n3',
        coupleId: 'c1',
        recipientId: 'u1',
        senderId: 'u2',
        type: CoupleNotificationType.capsule,
        title: 'Alex opened your Time Capsule ✨',
        body: 'Unsealed!',
        payload: const {'route': '/goals', 'tab': 'capsules'},
        createdAt: now,
      );
      final target = NotificationDeepLink.fromNotification(capsule);
      expect(target?.route, equals('/goals'));
      expect(target?.toLocation(), equals('/goals?tab=capsules'));
      expect(GoalsScreen.tabIndexFromQuery(target?.tab), equals(2));
    });
  });

  // ---------------------------------------------------------------------------
  // 2. Bucket List Filtering & Progress
  // ---------------------------------------------------------------------------
  group('Bucket List filtering & progress', () {
    final now = DateTime.utc(2026, 12, 26, 12, 0);
    final sampleItems = [
      BucketItem(
        id: 'b1',
        coupleId: 'c1',
        title: 'Watch sunset in Kyoto',
        category: BucketCategory.travel,
        isCompleted: false,
        createdBy: 'u1',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      BucketItem(
        id: 'b2',
        coupleId: 'c1',
        title: 'Homemade ramen night',
        category: BucketCategory.food,
        isCompleted: true,
        completedAt: now.subtract(const Duration(days: 1)),
        createdBy: 'u2',
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      BucketItem(
        id: 'b3',
        coupleId: 'c1',
        title: 'Ghibli marathon',
        category: BucketCategory.movies,
        isCompleted: false,
        createdBy: 'u1',
        createdAt: now.subtract(const Duration(hours: 4)),
      ),
      BucketItem(
        id: 'b4',
        coupleId: 'c1',
        title: 'Picnic under cherry blossoms',
        category: BucketCategory.travel,
        isCompleted: true,
        completedAt: now,
        createdBy: 'u2',
        createdAt: now.subtract(const Duration(days: 3)),
      ),
    ];

    test('computes progress summary and sorts incomplete items first', () {
      final summary = BucketListLogic.summarize(sampleItems);
      expect(summary.completed, equals(2));
      expect(summary.total, equals(4));
      expect(summary.fraction, closeTo(0.5, 0.001));
      expect(summary.label, equals('2 of 4 dreams done'));

      final empty = BucketListLogic.summarize(const []);
      expect(empty.label, equals('0 of 0 dreams done'));
      expect(empty.fraction, equals(0.0));

      final allSorted = BucketListLogic.filterAndSort(sampleItems);
      expect(allSorted.map((i) => i.id).toList(), equals(['b3', 'b1', 'b4', 'b2']));

      final travelOnly = BucketListLogic.filterAndSort(
        sampleItems,
        category: BucketCategory.travel,
      );
      expect(travelOnly.map((i) => i.id).toList(), equals(['b1', 'b4']));
    });

    testWidgets('GoalsScreen Bucket List tab filters by category pills and shows progress', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            goalsCurrentUserIdProvider.overrideWithValue('u1'),
            bucketItemsProvider.overrideWith(
              () => _StubBucketItemsController(sampleItems),
            ),
            savingsJarsProvider.overrideWith(
              () => _StubSavingsJarsController(const SavingsHubState()),
            ),
            timeCapsulesProvider.overrideWith(
              () => _StubTimeCapsulesController(const []),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const Scaffold(body: GoalsScreen(initialTab: 0)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 of 4 dreams done'), findsOneWidget);
      expect(find.text('Watch sunset in Kyoto'), findsOneWidget);
      expect(find.text('Ghibli marathon'), findsOneWidget);

      await tester.tap(find.text('✈️ Travel').first);
      await tester.pumpAndSettle();

      expect(find.text('Watch sunset in Kyoto'), findsOneWidget);
      expect(find.text('Picnic under cherry blossoms'), findsOneWidget);
      expect(find.text('Ghibli marathon'), findsNothing);
    });
  });

  // ---------------------------------------------------------------------------
  // 3. Date Fund Savings Jar Atomic Math & UI
  // ---------------------------------------------------------------------------
  group('Savings Jar atomic math', () {
    test('applyContribution handles deposits, withdrawals, rounding, and 0 floor', () {
      expect(
        SavingsJarMath.applyContribution(currentAmount: 1000, delta: 250.5),
        equals(1250.5),
      );
      expect(
        SavingsJarMath.applyContribution(currentAmount: 500, delta: -125.25),
        equals(374.75),
      );
      // Floors cleanly at 0 when withdrawal exceeds balance
      expect(
        SavingsJarMath.applyContribution(currentAmount: 100, delta: -450),
        equals(0.0),
      );
    });

    test('crossedMilestone detects 25%/50%/75%/100% crossings on deposits only', () {
      expect(
        SavingsJarMath.crossedMilestone(
          previousAmount: 200,
          nextAmount: 260,
          targetAmount: 1000,
        ),
        isTrue,
      );
      expect(
        SavingsJarMath.crossedMilestone(
          previousAmount: 260,
          nextAmount: 490,
          targetAmount: 1000,
        ),
        isFalse,
      );
      expect(
        SavingsJarMath.crossedMilestone(
          previousAmount: 900,
          nextAmount: 1000,
          targetAmount: 1000,
        ),
        isTrue,
      );
      // Withdrawals never trigger milestones
      expect(
        SavingsJarMath.crossedMilestone(
          previousAmount: 600,
          nextAmount: 400,
          targetAmount: 1000,
        ),
        isFalse,
      );
    });

    test('breakdownForJar computes per-partner net contributions and formats money', () {
      final now = DateTime.utc(2026, 12, 26);
      final logs = [
        SavingsLog(
          id: 'l1',
          jarId: 'j1',
          coupleId: 'c1',
          contributorId: 'u1',
          amount: 1500,
          note: 'Payday',
          createdAt: now,
        ),
        SavingsLog(
          id: 'l2',
          jarId: 'j1',
          coupleId: 'c1',
          contributorId: 'u2',
          amount: 1000,
          note: 'Coffee savings',
          createdAt: now,
        ),
        SavingsLog(
          id: 'l3',
          jarId: 'j1',
          coupleId: 'c1',
          contributorId: 'u1',
          amount: -250,
          note: 'Boba detour',
          createdAt: now,
        ),
      ];

      final breakdown = SavingsJarMath.breakdownForJar(
        logs: logs,
        jarId: 'j1',
        myUserId: 'u1',
      );
      expect(breakdown.myTotal, equals(1250));
      expect(breakdown.partnerTotal, equals(1000));
      expect(SavingsJarMath.formatMoney(1250, currency: '₱'), equals('₱1,250'));
      expect(
        SavingsJarMath.formatMoney(1250.5, currency: '\$'),
        equals('\$1,250.50'),
      );
    });

    testWidgets('GoalsScreen Date Fund tab renders jar progress, breakdown, and recent activity', (
      tester,
    ) async {
      final now = DateTime.utc(2026, 12, 26);
      final jar = SavingsJar(
        id: 'j1',
        coupleId: 'c1',
        title: 'Tokyo Ramen Trip',
        emoji: '✈️',
        currency: '₱',
        targetAmount: 10000,
        currentAmount: 6500,
        createdBy: 'u1',
        createdAt: now,
      );
      final log = SavingsLog(
        id: 'l1',
        jarId: 'j1',
        coupleId: 'c1',
        contributorId: 'u1',
        amount: 500,
        note: 'Skipped takeout',
        createdAt: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            goalsCurrentUserIdProvider.overrideWithValue('u1'),
            bucketItemsProvider.overrideWith(
              () => _StubBucketItemsController(const []),
            ),
            savingsJarsProvider.overrideWith(
              () => _StubSavingsJarsController(
                SavingsHubState(jars: [jar], logs: [log]),
              ),
            ),
            timeCapsulesProvider.overrideWith(
              () => _StubTimeCapsulesController(const []),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const Scaffold(body: GoalsScreen(initialTab: 1)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tokyo Ramen Trip'), findsOneWidget);
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('Add Deposit'), findsOneWidget);
      expect(find.text('Withdraw'), findsOneWidget);
      expect(find.text('Recent Activity'), findsOneWidget);
      expect(find.textContaining('Skipped takeout'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------------
  // 4. Time Capsule Lock/Unlock Masking & Reminders
  // ---------------------------------------------------------------------------
  group('Time Capsule lock/unlock masking & reminders', () {
    final now = DateTime.utc(2026, 12, 26, 12, 0);

    test('masks messageBody and photoPath for recipient before unlockAt', () {
      final sealedCapsule = TimeCapsule(
        id: 'cap1',
        coupleId: 'c1',
        authorId: 'u1',
        title: 'Open on our 1st Anniversary',
        occasionLabel: 'Open on our Anniversary',
        messageBody: 'Secret future love letter!',
        photoPath: 'capsules/c1/cap_1.jpg',
        unlockAt: now.add(const Duration(days: 14, hours: 6)),
        createdAt: now,
        hasPhoto: true,
      );

      // Recipient sees masked null body & photoPath while locked
      final forRecipient = TimeCapsuleLogic.maskForViewer(
        sealedCapsule,
        viewerUserId: 'u2',
        now: now,
      );
      expect(forRecipient.isContentMasked, isTrue);
      expect(forRecipient.messageBody, isNull);
      expect(forRecipient.photoPath, isNull);
      expect(forRecipient.hasPhoto, isTrue);
      expect(forRecipient.isUnlockedAt(now: now), isFalse);

      // Author retains their own locked note preview
      final forAuthor = TimeCapsuleLogic.maskForViewer(
        sealedCapsule,
        viewerUserId: 'u1',
        now: now,
      );
      expect(forAuthor.messageBody, equals('Secret future love letter!'));
      expect(forAuthor.authorLockedSummary, isNotNull);

      // Once unlockAt passes, recipient can read full content
      final afterUnlock = now.add(const Duration(days: 14, hours: 6, minutes: 1));
      final unlockedForRecipient = TimeCapsuleLogic.maskForViewer(
        sealedCapsule,
        viewerUserId: 'u2',
        now: afterUnlock,
      );
      expect(unlockedForRecipient.isUnlockedAt(now: afterUnlock), isTrue);
      expect(
        unlockedForRecipient.messageBody,
        equals('Secret future love letter!'),
      );
      expect(
        unlockedForRecipient.photoPath,
        equals('capsules/c1/cap_1.jpg'),
      );
    });

    test('formatCountdown & planUnlockReminders respect Quiet Hours', () {
      expect(
        TimeCapsuleLogic.formatCountdown(
          now.add(const Duration(days: 14, hours: 6)),
          now: now,
        ),
        equals('Unlocks in 14d 6h'),
      );
      expect(
        TimeCapsuleLogic.formatCountdown(
          now.subtract(const Duration(minutes: 1)),
          now: now,
        ),
        equals('Ready to unseal ✨'),
      );

      final localNow = DateTime(2026, 12, 26, 10, 0);
      final quietUnlock = DateTime(2027, 1, 1, 23, 30); // inside 22..8 quiet window
      final capsule = TimeCapsule(
        id: 'cap2',
        coupleId: 'c1',
        authorId: 'u1',
        title: 'Happy New Year',
        occasionLabel: 'Open on New Year’s Eve',
        unlockAt: quietUnlock.toUtc(),
        createdAt: localNow.toUtc(),
      );

      final plans = TimeCapsuleLogic.planUnlockReminders(
        capsules: [capsule],
        quietStartHour: 22,
        quietEndHour: 8,
        now: localNow,
      );
      expect(plans, hasLength(1));
      expect(
        SweetNudgeScheduler.isHourInQuietWindow(
          plans.first.scheduledAt.hour,
          quietStartHour: 22,
          quietEndHour: 8,
        ),
        isFalse,
      );
      expect(plans.first.scheduledAt.hour, equals(8));
      expect(plans.first.scheduledAt.minute, equals(5));
    });

    testWidgets('GoalsScreen Time Capsules tab hides sealed secret and reveals unseal CTA when ready', (
      tester,
    ) async {
      final liveNow = DateTime.now().toUtc();
      final sealedFromPartner = TimeCapsule(
        id: 'cap-locked',
        coupleId: 'c1',
        authorId: 'u2',
        title: 'Open on 6th Monthsary',
        occasionLabel: 'Open on our Monthsary',
        messageBody: 'TOP SECRET SHOULD BE MASKED',
        photoPath: 'capsules/c1/secret.jpg',
        unlockAt: liveNow.add(const Duration(days: 14, hours: 6)),
        createdAt: liveNow,
        hasPhoto: true,
      );
      final readyFromPartner = TimeCapsule(
        id: 'cap-ready',
        coupleId: 'c1',
        authorId: 'u2',
        title: 'Open Today!',
        occasionLabel: 'Future Date',
        messageBody: 'You made it to today!',
        unlockAt: liveNow.subtract(const Duration(hours: 1)),
        createdAt: liveNow.subtract(const Duration(days: 3)),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            goalsCurrentUserIdProvider.overrideWithValue('u1'),
            bucketItemsProvider.overrideWith(
              () => _StubBucketItemsController(const []),
            ),
            savingsJarsProvider.overrideWith(
              () => _StubSavingsJarsController(const SavingsHubState()),
            ),
            timeCapsulesProvider.overrideWith(
              () => _StubTimeCapsulesController([
                sealedFromPartner,
                readyFromPartner,
              ]),
            ),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const Scaffold(body: GoalsScreen(initialTab: 2)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Sealed secret is strictly masked from recipient
      expect(find.text('Open on 6th Monthsary'), findsOneWidget);
      expect(find.textContaining('TOP SECRET'), findsNothing);
      expect(find.textContaining('Unlocks in 14d'), findsOneWidget);

      // Unlocked capsule shows Break Wax Seal button
      expect(find.text('Open Today!'), findsOneWidget);
      expect(find.text('Break Wax Seal ✨'), findsOneWidget);
    });
  });

  // ---------------------------------------------------------------------------
  // 5. Shared Doodle Pad State (Undo / Clear / Eraser) & Home/Chat UI
  // ---------------------------------------------------------------------------
  group('Shared Doodle Pad state & UI wiring', () {
    test('DoodleCanvasState tracks multi-strokes, undo, clear, color, size & eraser', () {
      var state = const DoodleCanvasState();
      expect(state.isEmpty, isTrue);
      expect(state.canUndo, isFalse);
      expect(state.hasInk, isFalse);
      expect(kDoodlePaletteColors.length, equals(8));
      expect(DoodleBrushSize.values.length, equals(3));

      // Draw first stroke
      state = state
          .selectColor(kDoodlePaletteColors[1])
          .selectBrushSize(DoodleBrushSize.thick)
          .startStroke(const Offset(10, 10))
          .appendPoint(const Offset(25, 20))
          .appendPoint(const Offset(45, 35))
          .endStroke();

      expect(state.strokes, hasLength(1));
      expect(state.strokes.first.color, equals(kDoodlePaletteColors[1]));
      expect(state.strokes.first.strokeWidth, equals(DoodleBrushSize.thick.width));
      expect(state.canUndo, isTrue);
      expect(state.hasInk, isTrue);

      // Draw second eraser stroke
      state = state
          .setEraser(true)
          .startStroke(const Offset(20, 20))
          .appendPoint(const Offset(30, 30))
          .endStroke();

      expect(state.strokes, hasLength(2));
      expect(state.strokes.last.isEraser, isTrue);

      // Selecting a color turns eraser off
      state = state.selectColor(kDoodlePaletteColors[4]);
      expect(state.isEraser, isFalse);

      // Undo removes last stroke
      state = state.undo();
      expect(state.strokes, hasLength(1));
      expect(state.strokes.first.isEraser, isFalse);

      // Clear wipes canvas
      state = state.clear();
      expect(state.strokes, isEmpty);
      expect(state.canUndo, isFalse);
      expect(state.hasInk, isFalse);
    });

    testWidgets('DoodlePadSheet supports drawing, Undo, Clear, and destination switching', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const Scaffold(
              body: DoodlePadSheet(
                initialDestination: DoodleDestination.sendToChat,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially Undo is disabled
      IconButton undoBtn() => tester.widget<IconButton>(
            find.byKey(const ValueKey('doodle-undo-button')),
          );
      IconButton clearBtn() => tester.widget<IconButton>(
            find.byKey(const ValueKey('doodle-clear-button')),
          );
      expect(undoBtn().onPressed, isNull);
      expect(clearBtn().onPressed, isNull);

      // Draw a stroke on the canvas
      final canvasFinder = find.byKey(const ValueKey('doodle-canvas'));
      final center = tester.getCenter(canvasFinder);
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(const Offset(40, 25));
      await gesture.up();
      await tester.pump();

      expect(undoBtn().onPressed, isNotNull);
      expect(clearBtn().onPressed, isNotNull);

      // Undo returns canvas to empty
      await tester.tap(find.byKey(const ValueKey('doodle-undo-button')));
      await tester.pump();
      expect(undoBtn().onPressed, isNull);

      // Draw again and Clear
      final gesture2 = await tester.startGesture(center);
      await gesture2.moveBy(const Offset(-30, 30));
      await gesture2.up();
      await tester.pump();
      expect(clearBtn().onPressed, isNotNull);

      await tester.tap(find.byKey(const ValueKey('doodle-clear-button')));
      await tester.pump();
      expect(clearBtn().onPressed, isNull);

      // Switch destination to Pin Home and Both
      await tester.tap(find.text('Pin Home'));
      await tester.pumpAndSettle();
      expect(find.text('Pin Doodle to Home 📌'), findsOneWidget);

      await tester.tap(find.text('Both'));
      await tester.pumpAndSettle();
      expect(find.text('Send to Chat & Pin to Home ✨'), findsOneWidget);
    });

    testWidgets('LatestDoodleHomeCard & CoupleChatScreen expose Draw controls', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatCurrentUserIdProvider.overrideWithValue('u1'),
            coupleMessagesProvider.overrideWith(_StubChatMessagesController.new),
          ],
          child: MaterialApp(
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
            home: const Scaffold(
              body: Column(
                children: [
                  LatestDoodleHomeCard(
                    doodle: null,
                    myUserId: 'u1',
                    myName: 'Alex',
                    partnerName: 'Yuri',
                  ),
                  Expanded(child: CoupleChatScreen()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Draw for Yuri'), findsOneWidget);
      expect(find.byTooltip('Attach photo'), findsOneWidget);
      expect(find.byTooltip('Draw a doodle'), findsOneWidget);
    });
  });
}
