import 'dart:async';

import 'package:dearly/core/config/supabase_provider.dart';
import 'package:dearly/core/updater/semver.dart';
import 'package:dearly/core/updater/update_controller.dart';
import 'package:dearly/core/updater/update_service.dart';
import 'package:dearly/core/updater/update_sheet.dart';
import 'package:dearly/features/auth/presentation/auth_controller.dart';
import 'package:dearly/features/auth/presentation/welcome_screen.dart';
import 'package:dearly/features/home/domain/dashboard_models.dart';
import 'package:dearly/features/home/presentation/dashboard_providers.dart';
import 'package:dearly/features/onboarding/data/couple_repository.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/presentation/couple_state_provider.dart';
import 'package:dearly/features/pet/data/pet_repository.dart';
import 'package:dearly/features/pet/domain/pet_models.dart';
import 'package:dearly/features/pet/presentation/pet_providers.dart';
import 'package:dearly/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _availableUpdate = AppUpdate(
  installed: SemVer(0, 3, 0),
  latest: SemVer(0, 3, 1),
  notes: 'Welcome intro and root auto-updater',
  url: 'https://github.com/YuriRinkashime/peachytwo-dearly/releases/download/v0.3.1/dearly-v0.3.1.apk',
);

const _fakeUser = User(
  id: 'user-me',
  appMetadata: {},
  userMetadata: {},
  aud: 'authenticated',
  createdAt: '2026-01-01T00:00:00Z',
);

class _FakeUpdateService extends UpdateService {
  _FakeUpdateService(this.onCheck) : super(Dio());

  final Future<AppUpdate?> Function() onCheck;
  int checkCalls = 0;

  @override
  Future<AppUpdate?> checkForUpdate() {
    checkCalls++;
    return onCheck();
  }
}

class _TreatRepository extends Fake implements PetRepository {
  int awarded = 0;

  @override
  Future<int> awardTreats({
    required int amount,
    required String reason,
  }) async => awarded;
}

class _OfflinePetController extends CouplePetController {
  @override
  Future<CouplePet?> build() async => null;

  @override
  Future<void> refresh() async {}
}

class _FakeSessionController extends CoupleSessionController {
  _FakeSessionController(this._session);
  final CoupleSessionState _session;

  @override
  Future<CoupleSessionState> build() async => _session;
}

class _FakeStatusesController extends CoupleStatusesController {
  @override
  Future<List<PartnerStatus>> build() async => const [];
}

class _FakeCountdownsController extends CoupleCountdownsController {
  @override
  Future<List<CoupleCountdown>> build() async => const [];
}

class _FakeLoveNotesController extends LoveNotesController {
  @override
  Future<List<LoveNote>> build() async => const [];
}

class _FakeSharedListController extends SharedListController {
  @override
  Future<List<SharedListItem>> build() async => const [];
}

void _useCompactPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required _FakeUpdateService updateService,
  User? user,
  CoupleSessionState? session,
  PetRepository? treats,
  bool disableAnimations = false,
}) async {
  _useCompactPhone(tester);
  if (disableAnimations) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (treats != null) ...[
          petRepositoryProvider.overrideWithValue(treats),
          couplePetProvider.overrideWith(_OfflinePetController.new),
        ],
        supabaseConfiguredProvider.overrideWithValue(true),
        currentUserProvider.overrideWithValue(user),
        updateServiceProvider.overrideWithValue(updateService),
        appVersionProvider.overrideWith((ref) async => '0.3.0'),
        if (session != null) ...[
          coupleSessionProvider.overrideWith(
            () => _FakeSessionController(session),
          ),
          coupleStatusesProvider.overrideWith(_FakeStatusesController.new),
          coupleCountdownsProvider.overrideWith(_FakeCountdownsController.new),
          loveNotesProvider.overrideWith(_FakeLoveNotesController.new),
          sharedListProvider.overrideWith(_FakeSharedListController.new),
        ],
      ],
      child: const DearlyApp(),
    ),
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('WelcomeScreen & auth routing', () {
    testWidgets(
      'logged-out entry renders WelcomeScreen and routes to Sign Up and Sign In modes',
      (tester) async {
        final updater = _FakeUpdateService(() async => null);
        await _pumpApp(tester, updateService: updater);
        await tester.pumpAndSettle();

        expect(find.text('Are you new here?'), findsOneWidget);
        expect(
          find.text('Set up your private space for two, or welcome back.'),
          findsOneWidget,
        );
        expect(find.text("Yes, I'm new"), findsOneWidget);
        expect(find.text('No, I have an account'), findsOneWidget);
        expect(find.text('v0.3.0 ·'), findsOneWidget);
        expect(find.text('Check for updates'), findsOneWidget);

        final welcomeHero = tester.widget<Hero>(find.byType(Hero));
        expect(welcomeHero.tag, kDearlyDuoHeroTag);

        // Primary CTA -> Sign Up mode (/auth?mode=signup)
        await tester.tap(find.text("Yes, I'm new"));
        await tester.pumpAndSettle();

        expect(find.text('Create Account'), findsOneWidget);
        expect(find.text('Confirm Password'), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(3));
        expect(tester.widget<Hero>(find.byType(Hero)).tag, kDearlyDuoHeroTag);

        // Clean back button returns to /welcome
        await tester.tap(find.byTooltip('Back to Welcome'));
        await tester.pumpAndSettle();
        expect(find.text('Are you new here?'), findsOneWidget);

        // Secondary CTA -> Sign In mode (/auth?mode=signin)
        await tester.tap(find.text('No, I have an account'));
        await tester.pumpAndSettle();

        expect(find.text('Forgot password?'), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(2));
        expect(find.text('Confirm Password'), findsNothing);

        // Back button returns to /welcome again
        await tester.tap(find.byTooltip('Back to Welcome'));
        await tester.pumpAndSettle();
        expect(find.text('Are you new here?'), findsOneWidget);

        // Root update check ran only once across all navigations
        expect(updater.checkCalls, 1);
      },
    );

    testWidgets(
      'respects disableAnimations by settling immediately on frame 1',
      (tester) async {
        final updater = _FakeUpdateService(() async => null);
        await _pumpApp(tester, updateService: updater, disableAnimations: true);
        // Single frame pump (do not advance 900ms animation timer)
        await tester.pump();

        expect(find.text('Are you new here?'), findsOneWidget);

        final welcomeFinder = find.byType(WelcomeScreen);
        final fades = tester.widgetList<FadeTransition>(
          find.descendant(
            of: welcomeFinder,
            matching: find.byType(FadeTransition),
          ),
        );
        expect(fades, isNotEmpty);
        for (final fade in fades) {
          expect(fade.opacity.value, 1.0);
        }

        final slides = tester.widgetList<SlideTransition>(
          find.descendant(
            of: welcomeFinder,
            matching: find.byType(SlideTransition),
          ),
        );
        expect(slides, isNotEmpty);
        for (final slide in slides) {
          expect(slide.position.value, Offset.zero);
        }

        final emblemScale = tester.widget<ScaleTransition>(
          find
              .ancestor(
                of: find.byType(Hero),
                matching: find.byType(ScaleTransition),
              )
              .first,
        );
        expect(emblemScale.scale.value, 1.0);
      },
    );

    testWidgets('logged-in paired user bypasses /welcome straight to /home', (
      tester,
    ) async {
      final updater = _FakeUpdateService(() async => null);
      final pairedSession = CoupleSessionState(
        profile: const UserProfile(
          id: 'user-me',
          nickname: 'Mochi',
          coupleId: 'couple-1',
          onboardingCompleted: true,
        ),
        partnerProfile: const UserProfile(
          id: 'user-partner',
          nickname: 'Peachy',
          coupleId: 'couple-1',
          onboardingCompleted: true,
        ),
        couple: const CoupleSpace(
          id: 'couple-1',
          partnerAId: 'user-me',
          partnerBId: 'user-partner',
          coupleType: CoupleType.dating,
        ),
      );

      await _pumpApp(
        tester,
        updateService: updater,
        user: _fakeUser,
        session: pairedSession,
        disableAnimations: true,
      );
      await tester.pumpAndSettle();

      expect(find.text('Are you new here?'), findsNothing);
      expect(find.text('Us Right Now'), findsOneWidget);
      // Only root launch check ran (no duplicate check in HomeTabScreen)
      expect(updater.checkCalls, 1);
    });
  });

  testWidgets(
    'Peach Treat feedback requires a positive award from the server',
    (tester) async {
      final repo = _TreatRepository();
      await _pumpApp(
        tester,
        updateService: _FakeUpdateService(() async => null),
        user: _fakeUser,
        session: CoupleSessionState(
          profile: const UserProfile(
            id: 'user-me',
            nickname: 'Mochi',
            coupleId: 'couple-1',
            onboardingCompleted: true,
          ),
          couple: const CoupleSpace(
            id: 'couple-1',
            partnerAId: 'user-me',
            partnerBId: 'user-partner',
            coupleType: CoupleType.dating,
          ),
        ),
        disableAnimations: true,
        treats: repo,
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(DearlyApp)),
        listen: false,
      );
      final pet = container.read(couplePetProvider.notifier);
      final toast = find.text('+1 Peach Treat earned 🍑');
      await pet.awardTreats(amount: 1, reason: 'daily_question');
      await tester.pumpAndSettle();
      expect(toast, findsNothing);
      repo.awarded = 1;
      for (final reason in ['love_note', 'monthsary_task', 'daily_question']) {
        await pet.awardTreats(amount: 1, reason: reason);
        await tester.pumpAndSettle();
        expect(toast, findsOneWidget);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(toast, findsNothing);
      }
    },
  );

  group('Root-level auto-updater', () {
    testWidgets(
      'automatically opens UpdateSheet on /welcome when newer release exists',
      (tester) async {
        final updater = _FakeUpdateService(() async => _availableUpdate);
        await _pumpApp(tester, updateService: updater, disableAnimations: true);
        await tester.pumpAndSettle();

        expect(updater.checkCalls, 1);
        expect(find.byType(UpdateSheet), findsOneWidget);
        expect(find.text('v0.3.0 → v0.3.1'), findsOneWidget);
        expect(find.text(_availableUpdate.notes), findsOneWidget);

        await tester.tap(find.text('Later'));
        await tester.pumpAndSettle();
        expect(find.byType(UpdateSheet), findsNothing);
      },
    );

    testWidgets(
      'automatically opens UpdateSheet on /home once without duplicate checks',
      (tester) async {
        final updater = _FakeUpdateService(() async => _availableUpdate);
        final pairedSession = CoupleSessionState(
          profile: const UserProfile(
            id: 'user-me',
            nickname: 'Mochi',
            coupleId: 'couple-1',
            onboardingCompleted: true,
          ),
          couple: const CoupleSpace(
            id: 'couple-1',
            partnerAId: 'user-me',
            partnerBId: 'user-partner',
            coupleType: CoupleType.dating,
          ),
        );

        await _pumpApp(
          tester,
          updateService: updater,
          user: _fakeUser,
          session: pairedSession,
          disableAnimations: true,
        );
        await tester.pumpAndSettle();

        expect(updater.checkCalls, 1);
        expect(find.byType(UpdateSheet), findsOneWidget);
        expect(find.text('v0.3.0 → v0.3.1'), findsOneWidget);
      },
    );

    testWidgets(
      'manual Check for updates on /welcome shares in-flight launch check and shows feedback',
      (tester) async {
        final pending = Completer<AppUpdate?>();
        final updater = _FakeUpdateService(() => pending.future);

        await _pumpApp(tester, updateService: updater, disableAnimations: true);
        await tester.pump();
        await tester.pump();

        expect(updater.checkCalls, 1);

        await tester.tap(find.text('Check for updates'));
        await tester.pump();
        expect(find.text('Checking…'), findsOneWidget);

        pending.complete(null);
        await tester.pumpAndSettle();

        expect(updater.checkCalls, 1);
        expect(find.textContaining('all caught up'), findsOneWidget);
      },
    );
  });
}
