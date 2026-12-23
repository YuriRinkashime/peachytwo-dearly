import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/home_tab_screen.dart';
import 'package:dearly/features/home/presentation/dashboard_providers.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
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

class _FakeStatusesController extends CoupleStatusesController {
  _FakeStatusesController(this._items);
  final List<PartnerStatus> _items;

  @override
  Future<List<PartnerStatus>> build() async => _items;
}

class _FakeCountdownsController extends CoupleCountdownsController {
  _FakeCountdownsController(this._items);
  final List<CoupleCountdown> _items;

  @override
  Future<List<CoupleCountdown>> build() async => _items;
}

class _FakeLoveNotesController extends LoveNotesController {
  _FakeLoveNotesController(this._items);
  final List<LoveNote> _items;

  @override
  Future<List<LoveNote>> build() async => _items;
}

class _FakeSharedListController extends SharedListController {
  _FakeSharedListController(this._items);
  final List<SharedListItem> _items;

  @override
  Future<List<SharedListItem>> build() async => _items;
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('CountdownMath', () {
    test('daysUntil computes signed calendar days independent of time of day', () {
      final now = DateTime(2026, 6, 10, 23, 45);
      expect(CountdownMath.daysUntil(DateTime(2026, 6, 15, 0, 5), now: now), 5);
      expect(CountdownMath.daysUntil(DateTime(2026, 6, 10, 1, 0), now: now), 0);
      expect(
        CountdownMath.daysUntil(DateTime(2026, 6, 7, 12, 0), now: now),
        -3,
      );
    });

    test('daysTogether is 1-indexed from anniversary and null for future/null', () {
      final now = DateTime(2026, 6, 10);
      expect(CountdownMath.daysTogether(null, now: now), isNull);
      expect(CountdownMath.daysTogether(DateTime(2026, 6, 11), now: now), isNull);
      expect(CountdownMath.daysTogether(DateTime(2026, 6, 10), now: now), 1);
      expect(CountdownMath.daysTogether(DateTime(2026, 6, 1), now: now), 10);
      expect(CountdownMath.daysTogether(DateTime(2025, 6, 10), now: now), 366);
    });

    test('daysUntilNextAnniversary wraps past dates and clamps Feb 29', () {
      expect(
        CountdownMath.daysUntilNextAnniversary(
          DateTime(2024, 6, 10),
          now: DateTime(2026, 6, 10),
        ),
        0,
      );
      expect(
        CountdownMath.daysUntilNextAnniversary(
          DateTime(2024, 6, 20),
          now: DateTime(2026, 6, 10),
        ),
        10,
      );
      expect(
        CountdownMath.daysUntilNextAnniversary(
          DateTime(2024, 6, 5),
          now: DateTime(2026, 6, 10),
        ),
        360,
      );
      // Feb 29 anniversary in non-leap year 2026 clamps to Feb 28.
      expect(
        CountdownMath.daysUntilNextAnniversary(
          DateTime(2024, 2, 29),
          now: DateTime(2026, 2, 20),
        ),
        8,
      );
    });

    test('formatDaysBadge covers today, tomorrow, future, yesterday, past', () {
      final now = DateTime(2026, 6, 10);
      expect(
        CountdownMath.formatDaysBadge(DateTime(2026, 6, 10), now: now),
        'Today!',
      );
      expect(
        CountdownMath.formatDaysBadge(DateTime(2026, 6, 11), now: now),
        'Tomorrow',
      );
      expect(
        CountdownMath.formatDaysBadge(DateTime(2026, 6, 17), now: now),
        'In 7 days',
      );
      expect(
        CountdownMath.formatDaysBadge(DateTime(2026, 6, 9), now: now),
        'Yesterday',
      );
      expect(
        CountdownMath.formatDaysBadge(DateTime(2026, 6, 6), now: now),
        '4 days ago',
      );
    });

    test('selectFeatured prefers primary, then soonest upcoming, then latest past', () {
      final now = DateTime(2026, 6, 10);
      final past = CoupleCountdown(
        id: '1',
        coupleId: 'c1',
        title: 'Old Trip',
        targetDate: DateTime(2026, 5, 1),
        createdAt: now,
      );
      final soon = CoupleCountdown(
        id: '2',
        coupleId: 'c1',
        title: 'Concert',
        targetDate: DateTime(2026, 6, 14),
        createdAt: now,
      );
      final primaryLater = CoupleCountdown(
        id: '3',
        coupleId: 'c1',
        title: 'Next Visit',
        targetDate: DateTime(2026, 8, 1),
        isPrimary: true,
        createdAt: now,
      );

      expect(CountdownMath.selectFeatured(const [], now: now), isNull);
      expect(
        CountdownMath.selectFeatured([past, soon, primaryLater], now: now)?.id,
        '3',
      );
      expect(CountdownMath.selectFeatured([past, soon], now: now)?.id, '2');
      expect(CountdownMath.selectFeatured([past], now: now)?.id, '1');
    });
  });

  group('Phase 2 model parsing', () {
    test('MoodPreset includes all 8 cozy presets', () {
      final displays = MoodPreset.presets.map((m) => m.displayText).toList();
      expect(displays, [
        'Missing you 🥺',
        'Need cuddles 🫂',
        'Busy working 💻',
        'Craving coffee ☕',
        'Happy & cozy ✨',
        'Sleepy 😴',
        'Thinking of you 💭',
        'Hungry 🍜',
      ]);
    });

    test('PartnerStatus.fromJson parses mood, trimmed note, and timestamp', () {
      final status = PartnerStatus.fromJson({
        'user_id': 'user-1',
        'couple_id': 'couple-1',
        'mood_emoji': '☕',
        'mood_label': 'Craving coffee',
        'status_note': '  iced oat latte please  ',
        'updated_at': '2026-06-10T08:30:00Z',
      });

      expect(status.userId, 'user-1');
      expect(status.moodPill, 'Craving coffee ☕');
      expect(status.statusNote, 'iced oat latte please');
      expect(status.hasNote, isTrue);

      final blankNote = PartnerStatus.fromJson({
        'user_id': 'user-2',
        'couple_id': 'couple-1',
        'mood_emoji': '😴',
        'mood_label': 'Sleepy',
        'status_note': '   ',
        'updated_at': '2026-06-10T08:30:00Z',
      });
      expect(blankNote.statusNote, isNull);
      expect(blankNote.hasNote, isFalse);
    });

    test('CoupleCountdown.fromJson parses date-only accurately and defaults emoji', () {
      final countdown = CoupleCountdown.fromJson({
        'id': 'cd-1',
        'couple_id': 'couple-1',
        'title': '  Tokyo Reunion  ',
        'target_date': '2026-12-25',
        'icon_emoji': null,
        'is_primary': true,
        'created_by': 'user-1',
        'created_at': '2026-06-10T09:00:00Z',
      });

      expect(countdown.title, 'Tokyo Reunion');
      expect(countdown.targetDate, DateTime(2026, 12, 25));
      expect(countdown.iconEmoji, '💕');
      expect(countdown.isPrimary, isTrue);
    });

    test('LoveNote.fromJson maps all tints and falls back safely', () {
      for (final tint in LoveNoteTint.values) {
        expect(LoveNoteTint.fromDbValue(tint.dbValue), tint);
      }
      expect(LoveNoteTint.fromDbValue('unknown'), LoveNoteTint.blush);

      final note = LoveNote.fromJson({
        'id': 'note-1',
        'couple_id': 'couple-1',
        'author_id': 'user-b',
        'content': '  Proud of you today!  ',
        'paper_tint': 'lavender',
        'is_hearted': true,
        'created_at': '2026-06-10T10:00:00Z',
      });

      expect(note.content, 'Proud of you today!');
      expect(note.paperTint, LoveNoteTint.lavender);
      expect(note.isHearted, isTrue);
      expect(note.isAuthoredBy('user-b'), isTrue);
      expect(note.isAuthoredBy('user-a'), isFalse);
    });

    test('SharedListItem.fromJson maps categories and completion fields', () {
      for (final category in SharedListCategory.values) {
        expect(SharedListCategory.fromDbValue(category.dbValue), category);
      }
      expect(
        SharedListCategory.fromDbValue('unknown'),
        SharedListCategory.errands,
      );

      final item = SharedListItem.fromJson({
        'id': 'item-1',
        'couple_id': 'couple-1',
        'title': '  Buy strawberries  ',
        'category': 'groceries',
        'is_done': true,
        'created_by': 'user-a',
        'completed_by': 'user-b',
        'created_at': '2026-06-10T11:00:00Z',
      });

      expect(item.title, 'Buy strawberries');
      expect(item.category, SharedListCategory.groceries);
      expect(item.isDone, isTrue);
      expect(item.completedBy, 'user-b');
    });
  });

  group('HomeTabScreen Cozy Us Dashboard widget', () {
    testWidgets(
      'renders all 4 modules, adapts to long_distance, and opens settings sheet',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final now = DateTime.now().toUtc();
        final session = CoupleSessionState(
          profile: const UserProfile(
            id: 'me',
            nickname: 'Mochi',
            avatarUrl: 'preset:strawberry',
            coupleId: 'c1',
            onboardingCompleted: true,
          ),
          partnerProfile: const UserProfile(
            id: 'partner',
            nickname: 'Peachy',
            avatarUrl: 'preset:peach',
            coupleId: 'c1',
            onboardingCompleted: true,
          ),
          couple: CoupleSpace(
            id: 'c1',
            partnerAId: 'me',
            partnerBId: 'partner',
            coupleType: CoupleType.longDistance,
            anniversaryDate: DateTime(2025, 2, 14),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              coupleStatusesProvider.overrideWith(
                () => _FakeStatusesController([
                  PartnerStatus(
                    userId: 'partner',
                    coupleId: 'c1',
                    moodEmoji: '🥺',
                    moodLabel: 'Missing you',
                    statusNote: 'Call tonight?',
                    updatedAt: now,
                  ),
                ]),
              ),
              coupleCountdownsProvider.overrideWith(
                () => _FakeCountdownsController(const []),
              ),
              loveNotesProvider.overrideWith(
                () => _FakeLoveNotesController([
                  LoveNote(
                    id: 'n1',
                    coupleId: 'c1',
                    authorId: 'partner',
                    content: 'Drink water & take breaks!',
                    paperTint: LoveNoteTint.peach,
                    createdAt: now,
                  ),
                ]),
              ),
              sharedListProvider.overrideWith(
                () => _FakeSharedListController([
                  SharedListItem(
                    id: 'i1',
                    coupleId: 'c1',
                    title: 'Plan movie night',
                    category: SharedListCategory.dateIdeas,
                    createdAt: now,
                  ),
                ]),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) => MaterialApp(
                theme: ref.watch(themeControllerProvider).toThemeData(),
                home: const MediaQuery(
                  data: MediaQueryData(
                    disableAnimations: true,
                    size: Size(360, 780),
                  ),
                  child: Scaffold(body: HomeTabScreen()),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Us Right Now'), findsOneWidget);
        expect(find.text('Missing you 🥺'), findsOneWidget);
        expect(find.text('Days Until Next Visit'), findsOneWidget);

        final outerScroll = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Sticky Love Notes'),
          200,
          scrollable: outerScroll,
        );
        expect(find.text('Drink water & take breaks!'), findsOneWidget);
        expect(find.text('Love'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Shared Quick-List'),
          200,
          scrollable: outerScroll,
        );
        expect(find.text('Plan movie night'), findsOneWidget);

        // Scroll back to top and open dedicated Settings screen.
        await tester.scrollUntilVisible(
          find.byIcon(Icons.settings_rounded),
          -300,
          scrollable: outerScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.settings_rounded));
        await tester.pumpAndSettle();

        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Sign Out'), findsOneWidget);
        final settingsScroll = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Check for Updates'),
          250,
          scrollable: settingsScroll,
        );
        expect(find.text('Check for Updates'), findsOneWidget);
      },
    );

    testWidgets(
      'adapts countdown hero to anniversary days together for dating couples',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final tenDaysAgo = DateTime.now().subtract(const Duration(days: 9));
        final session = CoupleSessionState(
          profile: const UserProfile(
            id: 'me',
            nickname: 'Mochi',
            coupleId: 'c1',
            onboardingCompleted: true,
          ),
          partnerProfile: const UserProfile(
            id: 'partner',
            nickname: 'Peachy',
            coupleId: 'c1',
            onboardingCompleted: true,
          ),
          couple: CoupleSpace(
            id: 'c1',
            partnerAId: 'me',
            partnerBId: 'partner',
            coupleType: CoupleType.dating,
            anniversaryDate: DateTime(
              tenDaysAgo.year,
              tenDaysAgo.month,
              tenDaysAgo.day,
            ),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              coupleSessionProvider.overrideWith(
                () => _FakeSessionController(session),
              ),
              coupleStatusesProvider.overrideWith(
                () => _FakeStatusesController(const []),
              ),
              coupleCountdownsProvider.overrideWith(
                () => _FakeCountdownsController(const []),
              ),
              loveNotesProvider.overrideWith(
                () => _FakeLoveNotesController(const []),
              ),
              sharedListProvider.overrideWith(
                () => _FakeSharedListController(const []),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) => MaterialApp(
                theme: ref.watch(themeControllerProvider).toThemeData(),
                home: const MediaQuery(
                  data: MediaQueryData(
                    disableAnimations: true,
                    size: Size(360, 780),
                  ),
                  child: Scaffold(body: HomeTabScreen()),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Our Story & Countdowns'), findsOneWidget);
        expect(find.text('Day 10 together'), findsOneWidget);
      },
    );
  });
}
