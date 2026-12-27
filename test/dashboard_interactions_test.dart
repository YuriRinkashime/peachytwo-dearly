import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/presentation/widgets/countdown_section.dart';
import 'package:dearly/features/home/presentation/widgets/love_notes_section.dart';
import 'package:dearly/features/home/presentation/widgets/mood_status_section.dart';
import 'package:dearly/features/home/presentation/widgets/shared_list_section.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final theme in DearlyThemeId.values) {
    testWidgets('Compact Home interactions in ${theme.id}', (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      MoodPreset? shared;
      var note = LoveNote(
        id: 'n1',
        coupleId: 'us',
        authorId: 'partner',
        content: 'Movie night at eight?',
        createdAt: now,
      );
      var items = [
        for (final title in ['Strawberries', 'Train tickets'])
          SharedListItem(
            id: title,
            title: title,
            coupleId: 'us',
            createdAt: now,
          ),
      ];
      var deleteAttempts = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: theme.toThemeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: StatefulBuilder(
                builder: (context, setState) => Column(
                  children: [
                    MoodStatusSection(
                      myName: 'Berry',
                      partnerName: 'Mochi',
                      myAvatar: AvatarPreset.fromStorageValue('bunny'),
                      partnerAvatar: AvatarPreset.fromStorageValue('teddy'),
                      myStatus: null,
                      partnerStatus: PartnerStatus(
                        userId: 'partner',
                        coupleId: 'us',
                        moodEmoji: '💭',
                        moodLabel: 'Thinking of you',
                        updatedAt: now,
                      ),
                      onUpdateMyStatus: (mood, _) async => shared = mood,
                    ),
                    CountdownSection(
                      coupleType: CoupleType.longDistance,
                      anniversaryDate: null,
                      countdowns: [
                        CoupleCountdown(
                          id: 'visit',
                          coupleId: 'us',
                          title: 'Our next visit',
                          targetDate: DateTime(
                            now.year,
                            now.month,
                            now.day + 12,
                          ),
                          createdAt: now,
                        ),
                      ],
                      onAddCountdown: ({
                        required title,
                        required targetDate,
                        required iconEmoji,
                        required isPrimary,
                      }) async {},
                      onEditCountdown: ({
                        required id,
                        required title,
                        required targetDate,
                        required iconEmoji,
                        required isPrimary,
                      }) async {},
                      onDeleteCountdown: (_) async {},
                    ),
                    LoveNotesSection(
                      myUserId: 'me',
                      myName: 'Berry',
                      partnerName: 'Mochi',
                      notes: [note],
                      onCreateNote: (_, _) async {},
                      onToggleHeart: (n) async => setState(
                        () => note = n.copyWith(isHearted: !n.isHearted),
                      ),
                      onDeleteNote: (_) async {},
                    ),
                    SharedListSection(
                      items: items,
                      onAddItem: (_, _) async {},
                      onToggleItem: (item) async => setState(() {
                        // Completed items move to the bottom in the live list.
                        items = [
                          ...items.where((i) => i.id != item.id),
                          item.copyWith(isDone: !item.isDone),
                        ];
                      }),
                      onDeleteItem: (id) async {
                        // First simulate a rejected delete with the row retained.
                        if (++deleteAttempts == 1) return;
                        setState(() => items.removeWhere((i) => i.id == id));
                      },
                      onClearCompleted: () async {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mood = find.text('Thinking of you 💭');
      expect(tester.widget<Text>(mood).maxLines, 1);
      expect(
        find.ancestor(of: mood, matching: find.byType(FittedBox)),
        findsOneWidget,
      );
      Rect tile(String name) => tester.getRect(
        find
            .ancestor(of: find.text(name), matching: find.byType(Material))
            .first,
      );
      expect(tile('Berry').bottom, tile('Mochi').bottom);
      expect(tile('Berry').top, tile('Mochi').top);
      final count = tester.widget<Text>(find.text('12 days'));
      expect(
        count.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(find.text('Our next visit'), findsOneWidget);

      await tester.tap(find.text('Set mood'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sleepy 😴'));
      await tester.tap(find.text('Sleepy 😴'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Share Mood'));
      await tester.tap(find.text('Share Mood'));
      await tester.pumpAndSettle();
      expect(shared?.label, 'Sleepy');

      await tester.ensureVisible(find.text('Love'));
      await tester.tap(find.text('Love'));
      await tester.pumpAndSettle();
      expect(find.text('Loved'), findsOneWidget);

      final berries = find.text('Strawberries');
      await tester.ensureVisible(find.text('Train tickets'));
      await tester.tap(berries);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final strike = find.byKey(const ValueKey(('Strawberries', false)));
      double strikeOpacity() => tester
          .widget<FadeTransition>(
            find.descendant(of: strike, matching: find.byType(FadeTransition)),
          )
          .opacity
          .value;
      final overlay = tester.widget<RichText>(
        find.descendant(of: strike, matching: find.byType(RichText)),
      );
      expect(overlay.text.style?.decoration, TextDecoration.lineThrough);
      expect(strikeOpacity(), inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(strikeOpacity(), 1);
      expect(
        tester.widget<Text>(find.text('Train tickets')).style!.decoration,
        TextDecoration.none,
      );

      await tester.ensureVisible(berries);
      await tester.drag(berries, const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(deleteAttempts, 1);
      expect(berries.hitTestable(), findsOneWidget);
      await tester.drag(berries, const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(berries, findsNothing);
      expect(find.text('Train tickets'), findsOneWidget);
    });
  }
}
