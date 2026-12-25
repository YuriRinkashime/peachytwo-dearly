import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/pastel_selector.dart';
import 'package:dearly/features/decide/decide_screen.dart';
import 'package:dearly/features/decide/domain/decide_models.dart';
import 'package:dearly/features/decide/presentation/decide_providers.dart';
import 'package:dearly/features/goals/goals_screen.dart';
import 'package:dearly/features/home/home_shell_screen.dart';
import 'package:dearly/features/home/home_tab_screen.dart';
import 'package:dearly/features/memories/memories_screen.dart';
import 'package:dearly/features/play/play_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  testWidgets(
    '360dp floating navigation clears all five tabs and both wheel sheets',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(bottom: 24);
      addTearDown(tester.view.reset);
      const screens = {
        'Home': HomeTabScreen(),
        'Decide': DecideScreen(),
        'Play': PlayScreen(),
        'Memories': MemoriesScreen(),
        'Goals': GoalsScreen(),
      };
      final router = GoRouter(
        initialLocation: '/Home',
        routes: [
          StatefulShellRoute(
            builder: (_, _, shell) => shell,
            navigatorContainerBuilder: (_, shell, branches) =>
                HomeShellScreen(navigationShell: shell, branches: branches),
            branches: [
              for (final entry in screens.entries)
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: '/${entry.key}',
                      builder: (_, _) => entry.value,
                    ),
                  ],
                ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      SharedPreferences.setMockInitialValues({});
      final storage = await SharedPreferences.getInstance();
      final date = DateTime.utc(2026);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(storage),
            graphicsQualityProvider.overrideWithValue(GraphicsQuality.lite),
            decideActiveMatchesProvider.overrideWithValue([
              for (final title in ['Ramen', 'Tacos', 'Pizza'])
                DecideMatchEntry(
                  match: DecideMatch(
                    id: title,
                    coupleId: 'c',
                    cardId: title,
                    matchedAt: date,
                  ),
                  card: DecideCard(
                    id: title,
                    coupleId: 'c',
                    category: DecideCategory.food,
                    title: title,
                    emoji: '🍜',
                    createdAt: date,
                  ),
                ),
            ]),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: DearlyThemeId.strawberryMilk.toThemeData(
              graphicsQuality: GraphicsQuality.lite,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final nav = find.byWidgetPredicate(
        (w) => w is PastelSelector && w.pages != null,
      );
      for (final entry in screens.entries) {
        final tab = find.descendant(of: nav, matching: find.text(entry.key));
        expect(tab.hitTestable(), findsOneWidget);
        await tester.tap(tab);
        await tester.pumpAndSettle();
        final screen = find.byType(entry.value.runtimeType);
        expect(screen, findsOneWidget);
        if (entry.key == 'Decide') {
          for (final quick in [true, false]) {
            await tester.tap(
              find.text(quick ? 'Quick Spin' : 'Spin Wheel').first,
            );
            await tester.pumpAndSettle();
            if (quick) {
              for (var i = 0; i < 2; i++) {
                await tester.enterText(
                  find.byType(TextField).at(i),
                  i == 0 ? 'Coffee' : 'Tea',
                );
              }
              await tester.pumpAndSettle();
            }
            final action = find.text(
              quick ? 'Spin (2 options)' : 'Spin the Wheel',
            );
            expect(action.hitTestable(), findsOneWidget);
            expect(
              find
                  .descendant(of: nav, matching: find.text('Home'))
                  .hitTestable(),
              findsNothing,
            );

            await tester.tap(action);
            await tester.pumpAndSettle();
            expect(find.text('Spin Again').hitTestable(), findsOneWidget);
            expect(
              tester.getBottomLeft(find.text('Spin Again')).dy,
              lessThan(736),
            );

            Navigator.of(tester.element(find.text('Spin Again'))).pop();
            await tester.pumpAndSettle();
          }
        }
        final scroll = find
            .descendant(
              of: screen,
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first;
        final position = tester.state<ScrollableState>(scroll).position;
        // Lazy lists refine their estimated extent after building the last cards.
        for (var i = 0; i < 4 && position.extentAfter > 0; i++) {
          position.jumpTo(position.maxScrollExtent);
          await tester.pumpAndSettle();
        }
        expect(position.extentAfter, 0);

        final top = tester.getTopLeft(nav).dy;
        final last = find
            .descendant(of: screen, matching: find.byType(Text))
            .evaluate()
            .where((e) => e.renderObject?.attached ?? false);
        expect(last, isNotEmpty);
        for (final e in last) {
          final box = e.renderObject! as RenderBox;
          if (!box.hasSize) continue;
          final x = box.localToGlobal(Offset.zero).dx;
          if (x >= 0 && x < 360) {
            expect(
              box.localToGlobal(Offset(0, box.size.height)).dy,
              lessThan(top),
              reason: '${entry.key} ${e.widget}',
            );
          }
        }
        expect(tester.takeException(), isNull);
      }
    },
  );
}
