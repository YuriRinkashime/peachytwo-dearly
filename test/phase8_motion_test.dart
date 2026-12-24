import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/dearly_duo.dart';
import 'package:dearly/core/widgets/photo_preview.dart';
import 'package:dearly/core/widgets/swipe_section.dart';
import 'package:dearly/features/decide/domain/decide_models.dart';
import 'package:dearly/features/decide/presentation/widgets/decide_swipe_deck.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/pet/presentation/widgets/couple_pet_illustration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final theme in DearlyThemeId.values) {
    testWidgets('Badge clearance and pet artwork in ${theme.label}', (
      tester,
    ) async {
      for (final size in [76.0, 96.0, 148.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme.toThemeData(
              graphicsQuality: size == 76
                  ? GraphicsQuality.lite
                  : GraphicsQuality.high,
            ),
            themeAnimationDuration: Duration.zero,
            home: Scaffold(
              body: Column(
                children: [
                  DearlyDuo(
                    width: size,
                    symbol: Icons.quiz_rounded,
                    animate: false,
                  ),
                  Wrap(
                    children: [
                      for (final species in PetSpecies.values)
                        for (final stage in PetStage.values)
                          for (final accessory in [
                            null,
                            ...PetAccessory.values,
                          ])
                            CouplePetIllustration(
                              species: species,
                              stage: stage,
                              size: 54,
                              animate: false,
                              sleepy: size == 96,
                              accessory: accessory,
                            ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        final badge = tester.getRect(find.byKey(const ValueKey('duo-badge')));
        final characters = tester.getRect(
          find.byKey(const ValueKey('duo-characters')),
        );
        expect(characters.top - badge.bottom, closeTo(.1 * size, .01));
        expect(badge.center.dx, closeTo(characters.center.dx, .01));
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final (quality, reduced) in [
    (GraphicsQuality.lite, false),
    (GraphicsQuality.balanced, false),
    (GraphicsQuality.high, true),
    (GraphicsQuality.high, false),
  ]) {
    final ultra = quality == GraphicsQuality.high && !reduced;
    testWidgets(
      'Interactive back and sheet policy for ${quality.label}, reduced=$reduced',
      (tester) async {
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: key,
            theme: DearlyThemeId.matchaCream.toThemeData(
              graphicsQuality: quality,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: child!,
            ),
            home: const Scaffold(body: Text('Base')),
          ),
        );
        key.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Center(child: Text('Pushed'))),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.text('Pushed'));
        expect(context.sheetMotion?.curve is DearlySpring, ultra);
        if (reduced || quality == GraphicsQuality.lite) {
          expect(context.sheetMotion?.duration, Duration.zero);
        }
        final gesture = await tester.startGesture(const Offset(3, 320));
        await gesture.moveBy(const Offset(50, 0));
        await gesture.moveBy(const Offset(160, 0));
        await tester.pump();
        expect(key.currentState!.userGestureInProgress, ultra);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.text('Pushed'), findsOneWidget);
        await tester.dragFrom(const Offset(2, 320), const Offset(640, 0));
        await tester.pumpAndSettle();
        expect(find.text(ultra ? 'Base' : 'Pushed'), findsOneWidget);
      },
    );
  }

  testWidgets('Decide drag owns the card, then a drag outside can page', (
    tester,
  ) async {
    final pages = PageController(initialPage: 1);
    addTearDown(pages.dispose);
    final votes = <bool>[];
    final modes = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: DearlyThemeId.warmPeach.toThemeData(
          graphicsQuality: GraphicsQuality.high,
        ),
        home: Scaffold(
          body: PageView(
            controller: pages,
            children: [
              const Text('Home'),
              Column(
                children: [
                  const SizedBox(
                    height: 60,
                    child: Center(child: Text('Decide')),
                  ),
                  Expanded(
                    child: SwipeSection(
                      index: 0,
                      length: 2,
                      onChanged: modes.add,
                      child: SingleChildScrollView(
                        child: DecideSwipeDeck(
                          queue: [
                            DecideCard(
                              id: 'picnic',
                              coupleId: 'us',
                              category: DecideCategory.date,
                              title: 'Picnic',
                              createdAt: DateTime(2026),
                            ),
                          ],
                          selectedCategory: null,
                          passedCount: 0,
                          canUndo: false,
                          myUserId: 'me',
                          partnerName: 'Partner',
                          onSelectCategory: (_) {},
                          onSwipe: (_, liked) async => votes.add(liked),
                          onUndo: () async {},
                          onAddIdea: () {},
                          onResetPassed: () async {},
                          onArchiveCard: (_) async {},
                          onDeleteCard: (_) async {},
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const Text('Play'),
            ],
          ),
        ),
      ),
    );
    for (final direction in [-1.0, 1.0]) {
      await tester.drag(
        find.byKey(const ValueKey('picnic')),
        Offset(direction * 290, 0),
      );
      await tester.pumpAndSettle();
      expect(pages.page, 1);
      expect(modes, isEmpty);
    }
    expect(votes, [false, true]);
    await tester.drag(find.text('Decide'), const Offset(-590, 0));
    await tester.pumpAndSettle();
    expect(pages.page, 2);
  });

  testWidgets(
    'Root photo covers nav, springs back, protects zoom and pulls down',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: DearlyThemeId.strawberryMilk.toThemeData(
            graphicsQuality: GraphicsQuality.high,
          ),
          home: Scaffold(
            bottomNavigationBar: const Text('Floating bar'),
            body: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => const Center(
                  child: SizedBox.square(
                    dimension: 110,
                    child: PhotoPreview(
                      tag: 'photo',
                      url: 'https://example.org/p.jpg',
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(PhotoPreview));
      await tester.pumpAndSettle();
      expect(find.text('Floating bar'), findsNothing);
      expect(find.byType(Hero), findsOneWidget);
      final viewer = find.byType(InteractiveViewer);
      await tester.drag(viewer, const Offset(0, 45));
      await tester.pumpAndSettle();
      expect(viewer, findsOneWidget);
      final zoom = tester
          .widget<InteractiveViewer>(viewer)
          .transformationController!;
      zoom.value = Matrix4.diagonal3Values(2, 2, 1);
      await tester.pumpAndSettle();
      await tester.drag(viewer, const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(viewer, findsOneWidget);
      zoom.value = Matrix4.identity();
      await tester.pumpAndSettle();
      await tester.drag(viewer, const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(find.text('Floating bar'), findsOneWidget);
    },
  );
}
