import 'package:dearly/core/preferences/device_preferences.dart';
import 'package:dearly/core/preferences/device_preferences_provider.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/core/widgets/cozy_motion.dart';
import 'package:dearly/core/widgets/pastel_selector.dart';
import 'package:dearly/features/auth/presentation/auth_screen.dart';
import 'package:dearly/features/home/home_shell_screen.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/onboarding/presentation/couple_type_picker.dart';
import 'package:dearly/features/onboarding/presentation/onboarding_wizard_screen.dart';
import 'package:dearly/features/onboarding/presentation/pairing_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Session extends CoupleSessionController {
  _Session({this.invite});
  final CoupleSpace? invite;
  String? submitted;

  @override
  Future<CoupleSessionState> build() async => CoupleSessionState(
    profile: const UserProfile(id: 'me', onboardingCompleted: true),
    couple: invite,
  );

  void emitCouple(CoupleSpace space) {
    state = AsyncData(
      CoupleSessionState(
        profile: UserProfile(
          id: 'me',
          coupleId: space.id,
          onboardingCompleted: true,
        ),
        couple: space,
      ),
    );
  }

  @override
  Future<CoupleSpace> pairWithInviteCode(String code) async {
    submitted = code;
    emitCouple(_paired);
    return _paired;
  }
}

const _paired = CoupleSpace(
  id: 'us',
  partnerAId: 'me',
  partnerBId: 'you',
  coupleType: CoupleType.dating,
);

CoupleSpace _invite(int hours) => CoupleSpace(
  id: 'us',
  partnerAId: 'me',
  coupleType: CoupleType.dating,
  inviteCode: 'K7M9PQ',
  inviteExpiresAt: DateTime.now().toUtc().add(Duration(hours: hours)),
);

void _compact(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 680);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _open(
  WidgetTester tester,
  Widget child, {
  _Session? session,
}) async {
  _compact(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (session != null) coupleSessionProvider.overrideWith(() => session),
      ],
      child: Consumer(
        builder: (context, ref, _) => MaterialApp(
          theme: ref.watch(themeControllerProvider).toThemeData(),
          home: child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('auth modes retain the email and change the password fields', (
    tester,
  ) async {
    await _open(tester, const AuthScreen());
    await tester.enterText(find.byType(TextField).first, 'a@example.com');
    await _tap(tester, 'Sign Up');
    expect(find.byType(TextField), findsNWidgets(3));
    final selector = find.byType(PastelSelector);
    final surfaces = tester
        .widgetList<DecoratedBox>(
          find.descendant(of: selector, matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration)
        .whereType<ShapeDecoration>();
    expect(surfaces.map((shape) => shape.shadows), [null, null]);
    final signIn = tester.widget<InkWell>(
      find
          .ancestor(of: find.text('Sign In'), matching: find.byType(InkWell))
          .first,
    );
    expect(
      signIn.overlayColor?.resolve({WidgetState.pressed}),
      DearlyPalette.strawberryMilk.selectionGlow,
    );
    await _tap(tester, 'Sign In');
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('a@example.com'), findsOneWidget);
  });

  testWidgets('all themes preview and the selected story survives Back', (
    tester,
  ) async {
    await _open(tester, const OnboardingWizardScreen());
    await tester.enterText(
      find.byKey(const ValueKey('onboarding-nickname')),
      'Berry',
    );
    await _tap(tester, 'Continue');
    for (final theme in DearlyThemeId.values) {
      await _tap(tester, theme.label);
      expect(
        tester.element(find.text('Continue')).dearlyPalette.primary,
        theme.palette.primary,
      );
    }
    await _tap(tester, 'Continue');
    // Graphics Quality step right after Theme Picker.
    expect(find.text('Balanced (Recommended)'), findsOneWidget);
    await _tap(tester, 'Continue');
    // Notifications & Privacy step before Story.
    expect(find.text('Nudges & Privacy'), findsOneWidget);
    await _tap(tester, 'Continue');
    for (final type in CoupleType.values) {
      await _tap(tester, type.label);
      expect(
        tester.widget<CoupleTypePicker>(find.byType(CoupleTypePicker)).value,
        type,
      );
    }
    await _tap(tester, 'Back');
    await _tap(tester, 'Continue');
    expect(
      tester.widget<CoupleTypePicker>(find.byType(CoupleTypePicker)).value,
      CoupleType.engagedMarried,
    );
  });

  testWidgets(
    'Lite ends ongoing entrances and presses without replaying them',
    (tester) async {
      Future<void> render(GraphicsQuality quality) => tester.pumpWidget(
        MaterialApp(
          themeAnimationDuration: Duration.zero,
          theme: DearlyThemeId.warmPeach.toThemeData(graphicsQuality: quality),
          home: const Scaffold(
            body: Center(
              child: CozyEntrance(child: CozyPressScale(child: Text('Press'))),
            ),
          ),
        ),
      );
      double scale() => tester
          .widget<ScaleTransition>(
            find.descendant(
              of: find.byType(CozyPressScale),
              matching: find.byType(ScaleTransition),
            ),
          )
          .scale
          .value;
      double opacity() => tester
          .widget<FadeTransition>(
            find.descendant(
              of: find.byType(CozyEntrance),
              matching: find.byType(FadeTransition),
            ),
          )
          .opacity
          .value;
      await render(GraphicsQuality.high);
      await tester.pump(const Duration(milliseconds: 80));
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Press')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(scale(), lessThan(1));
      expect(opacity(), lessThan(1));
      await render(GraphicsQuality.lite);
      expect(opacity(), 1);
      expect(scale(), 1);
      await gesture.up();
      await render(GraphicsQuality.balanced);
      expect(opacity(), 1);
      expect(scale(), 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Pairing keeps the tabs anchored on rapid mode changes', (
    tester,
  ) async {
    await _open(tester, const PairingScreen(), session: _Session());
    final join = find.text('Join Partner');
    final anchor = tester.getCenter(join);
    await tester.tap(join);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getCenter(join), anchor);
    expect(find.byType(CoupleTypePicker), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.text('Create Our Space').first);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(tester.getCenter(join), anchor);
  });

  testWidgets('manual code edits, invalid characters, paste and pairing', (
    tester,
  ) async {
    final session = _Session();
    await _open(tester, const PairingScreen(), session: session);
    await _tap(tester, 'Join Partner');
    final field = find.byType(TextField);
    final controller = tester.widget<TextField>(field).controller!;
    await tester.enterText(field, '01abcd');
    await _tap(tester, 'Pair With Partner');
    expect(session.submitted, isNull);
    expect(find.textContaining('0, O, 1, or I'), findsOneWidget);
    await tester.enterText(field, '234567');
    expect(controller.text, '234567');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(controller.text, '23456');
    await tester.enterText(field, ' abc-234 ');
    expect(controller.text, 'ABC234');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') return {'text': ' k7m-9pq '};
        return null;
      },
    );
    await _tap(tester, 'Paste code');
    expect(controller.text, 'K7M9PQ');
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('M')));
    await tester.pump();
    expect(
      controller.selection,
      const TextSelection(baseOffset: 2, extentOffset: 3),
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(session.submitted, 'K7M9PQ');
    expect(find.text('You’re paired!'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('You’re paired!'), findsNothing);
  });

  testWidgets('reduced motion keeps the confirmation without flying hearts', (
    tester,
  ) async {
    final session = _Session();
    await _open(
      tester,
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true, size: Size(320, 680)),
        child: PairingScreen(),
      ),
      session: session,
    );
    session.emitCouple(_paired);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('You’re paired!'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));
    await tester.pumpAndSettle();
    expect(find.text('You’re paired!'), findsNothing);
  });

  testWidgets(
    'owner sees the current QR only and celebrates once on partner arrival',
    (tester) async {
      final session = _Session(invite: _invite(2));
      await _open(tester, const PairingScreen(), session: session);
      expect(find.text('K7M9PQ'), findsOneWidget);
      expect(
        tester.widget<QrImageView>(find.byType(QrImageView)).semanticsLabel,
        contains('K7M9PQ'),
      );
      expect(find.text('Share Invite Card'), findsOneWidget);
      expect(find.text('Copy Invite Code'), findsOneWidget);
      session.emitCouple(_invite(-1));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Generate Fresh Code'), findsOneWidget);
      session.emitCouple(_paired);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('You’re paired!'), findsOneWidget);
      await tester.pumpAndSettle();
      session.emitCouple(_paired);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('You’re paired!'), findsNothing);
    },
  );

  testWidgets(
    'floating navigation selects all five branches on a small phone',
    (tester) async {
      _compact(tester);
      const labels = ['Home', 'Decide', 'Play', 'Memories', 'Goals'];
      final router = GoRouter(
        initialLocation: '/Home',
        routes: [
          StatefulShellRoute(
            builder: (_, _, shell) => shell,
            navigatorContainerBuilder: (_, shell, branches) =>
                HomeShellScreen(navigationShell: shell, branches: branches),
            branches: [
              for (final label in labels)
                StatefulShellBranch(
                  preload: true,
                  routes: [
                    GoRoute(
                      path: '/$label',
                      builder: (_, _) => Center(
                        child: CozyEntrance(child: Text('$label body')),
                      ),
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
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(storage)],
          child: Consumer(
            builder: (context, ref, _) => MaterialApp.router(
              routerConfig: router,
              themeAnimationDuration: Duration.zero,
              theme: DearlyThemeId.midnightLavender.toThemeData(
                graphicsQuality: ref.watch(graphicsQualityProvider),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.text('Home body'), const Offset(-260, 0));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/Decide');
      expect(find.text('Decide body'), findsOneWidget);
      await tester.drag(find.text('Decide body'), const Offset(260, 0));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/Home');
      final prefs = ProviderScope.containerOf(
        tester.element(find.byType(HomeShellScreen)),
      ).read(devicePreferencesProvider.notifier);
      await prefs.setGraphicsQuality(GraphicsQuality.high);
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsOneWidget);
      double pageStiffness() => tester
          .widget<PageView>(find.byType(PageView))
          .controller!
          .position
          .physics
          .spring
          .stiffness;
      final highStiffness = pageStiffness();
      final indicator = find.descendant(
        of: find.byType(PastelSelector),
        matching: find.byType(FractionallySizedBox),
      );
      final start = tester.getCenter(indicator).dx;
      await tester.tap(find.text('Play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final middle = tester.getCenter(indicator).dx;
      await tester.pumpAndSettle();
      expect(middle, greaterThan(start));
      expect(middle, lessThan(tester.getCenter(indicator).dx));
      // Revisit every preloaded branch twice, including non-adjacent jumps.
      for (final label in [...labels, ...labels]) {
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 170));
        await tester.pump();
        final entrance = find.ancestor(
          of: find.text('$label body'),
          matching: find.byType(CozyEntrance),
        );
        final fade = find.descendant(
          of: entrance,
          matching: find.byType(FadeTransition),
        );
        expect(fade, findsOneWidget, reason: label);
        expect(
          tester.widget<FadeTransition>(fade).opacity.value,
          lessThan(1),
          reason: label,
        );
        await tester.pumpAndSettle();
        expect(tester.widget<FadeTransition>(fade).opacity.value, 1);
      }
      await prefs.setGraphicsQuality(GraphicsQuality.lite);
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
      expect(pageStiffness(), greaterThan(highStiffness));
      await tester.tap(find.text('Home'));
      await tester.pump();
      expect(tester.getCenter(indicator).dx, closeTo(start, .01));
      for (final label in labels) {
        await _tap(tester, label);
        expect(find.text('$label body'), findsOneWidget);
      }
    },
  );
}
