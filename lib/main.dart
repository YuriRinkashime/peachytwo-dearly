import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_config.dart';
import 'core/config/supabase_provider.dart';
import 'core/notifications/notification_models.dart';
import 'core/notifications/notification_providers.dart';
import 'core/preferences/device_preferences_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/dearly_theme.dart';
import 'core/updater/update_controller.dart';
import 'core/widgets/home_widget_sync.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/chat/presentation/chat_providers.dart';
import 'features/decide/presentation/decide_providers.dart';
import 'features/home/domain/dashboard_models.dart';
import 'features/home/presentation/dashboard_providers.dart';
import 'features/memories/presentation/memories_providers.dart';
import 'features/onboarding/presentation/couple_state_provider.dart';
import 'features/pet/domain/pet_models.dart';
import 'features/pet/presentation/pet_providers.dart';
import 'features/play/presentation/play_providers.dart';
import 'features/settings/presentation/widgets/pin_lock_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = await AppConfig.load();
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    prefs = null;
  }

  var supabaseReady = false;
  if (config.isConfigured) {
    try {
      supabaseReady = await initializeSupabaseIfConfigured(config);
    } catch (_) {
      supabaseReady = false;
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        supabaseInitializedProvider.overrideWithValue(supabaseReady),
        if (prefs != null) sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const DearlyApp(),
    ),
  );
}

/// Central lifecycle observer that locks Privacy PIN on backgrounding and
/// performs a clean, debounced Realtime re-sync across active couple providers
/// when the app resumes from background.
class AppLifecycleObserver with WidgetsBindingObserver {
  AppLifecycleObserver(
    this._ref, {
    this.minResumeInterval = const Duration(seconds: 3),
  });

  final WidgetRef _ref;
  final Duration minResumeInterval;
  DateTime? _lastResumeSyncAt;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inForeground = state == AppLifecycleState.resumed;
    _ref.read(isAppInForegroundProvider.notifier).setForeground(inForeground);
    if (state == AppLifecycleState.paused) {
      _ref.read(pinLockControllerProvider.notifier).lockIfEnabled();
    } else if (state == AppLifecycleState.resumed) {
      unawaited(resyncOnResume());
    }
  }

  Future<void> resyncOnResume({DateTime? now}) async {
    final current = (now ?? DateTime.now()).toUtc();
    if (_lastResumeSyncAt != null &&
        current.difference(_lastResumeSyncAt!) < minResumeInterval) {
      return;
    }
    _lastResumeSyncAt = current;

    if (!_ref.read(supabaseConfiguredProvider)) return;
    final user = _ref.read(currentUserProvider);
    final session = _ref.read(coupleSessionProvider).asData?.value;
    if (user == null || session == null || !session.isPaired) return;

    await Future.wait([
      _safeRun(() => _ref.read(coupleStatusesProvider.notifier).refresh()),
      _safeRun(() => _ref.read(coupleCountdownsProvider.notifier).refresh()),
      _safeRun(() => _ref.read(loveNotesProvider.notifier).refresh()),
      _safeRun(() => _ref.read(sharedListProvider.notifier).refresh()),
      _safeRun(() => _ref.read(coupleNotificationsProvider.notifier).refresh()),
      _safeRun(() => _ref.read(coupleMessagesProvider.notifier).refresh()),
      _safeRun(() => _ref.read(couplePetProvider.notifier).refresh()),
      _safeRun(() => _ref.read(petDiaryProvider.notifier).refresh()),
      _safeRun(() => _ref.read(dailyPromptProvider.notifier).refresh()),
      _safeRun(() => _ref.read(totSessionProvider.notifier).refresh()),
      _safeRun(() => _ref.read(sentenceRoundProvider.notifier).refresh()),
      _safeRun(() => _ref.read(likelyRoundsProvider.notifier).refresh()),
      _safeRun(() => _ref.read(coupleTriviaProvider.notifier).refresh()),
      _safeRun(() => _ref.read(decideCardsProvider.notifier).refresh()),
      _safeRun(() => _ref.read(decideMatchesProvider.notifier).refresh()),
      _safeRun(() => _ref.read(memoriesProvider.notifier).refresh()),
    ]);
  }

  Future<void> _safeRun(Future<void> Function() task) async {
    try {
      await task();
    } catch (_) {
      // Never crash resume sync if an individual provider is offline.
    }
  }
}

class DearlyApp extends ConsumerStatefulWidget {
  const DearlyApp({super.key});

  @override
  ConsumerState<DearlyApp> createState() => _DearlyAppState();
}

class _DearlyAppState extends ConsumerState<DearlyApp> {
  late final AppLifecycleObserver _lifecycleObserver;
  Listenable? _routerListenable;
  NotificationRouteTarget? _pendingNotificationTarget;
  StreamSubscription<Uri?>? _widgetClickSub;

  BuildContext? _resolveRootOverlayContext() =>
      ref.read(rootNavigatorKeyProvider).currentState?.overlay?.context;

  bool _isTransientRoute() {
    final path = ref
        .read(appRouterProvider)
        .routerDelegate
        .currentConfiguration
        .uri
        .path;
    if (path == '/loading') return true;
    final configured = ref.read(supabaseConfiguredProvider);
    final user = ref.read(currentUserProvider);
    if (configured &&
        user != null &&
        !ref.read(coupleSessionProvider).hasValue) {
      return true;
    }
    return false;
  }

  void _syncActiveRoute() {
    final path = ref
        .read(appRouterProvider)
        .routerDelegate
        .currentConfiguration
        .uri
        .path;
    ref.read(activeRouteProvider.notifier).setRoute(path);
  }

  void _onRouteChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncActiveRoute();
      if (_isTransientRoute()) return;
      _flushPendingNotificationRoute();
      ref
          .read(updateControllerProvider.notifier)
          .presentPendingUpdateIfReady(
            _resolveRootOverlayContext,
            isTransientRoute: _isTransientRoute,
          );
    });
  }

  void _handleNotificationPayload(String? rawPayload) {
    final target = NotificationDeepLink.parsePayload(rawPayload);
    if (target == null) return;
    _pendingNotificationTarget = target;
    _flushPendingNotificationRoute();
  }

  void _flushPendingNotificationRoute() {
    final target = _pendingNotificationTarget;
    if (target == null || !mounted) return;
    final session = ref.read(coupleSessionProvider).asData?.value;
    if (session == null || !session.isPaired) return;
    _pendingNotificationTarget = null;
    final router = ref.read(appRouterProvider);
    final location = target.toLocation();
    if (target.isShellTabRoute) {
      router.go(location);
    } else {
      router.push(location);
    }
  }

  @override
  void initState() {
    super.initState();
    _lifecycleObserver = AppLifecycleObserver(ref);
    WidgetsBinding.instance.addObserver(_lifecycleObserver);
    final routerDelegate = ref.read(appRouterProvider).routerDelegate;
    _routerListenable = routerDelegate;
    routerDelegate.addListener(_onRouteChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncActiveRoute();
      ref
          .read(isAppInForegroundProvider.notifier)
          .setForeground(
            WidgetsBinding.instance.lifecycleState == null ||
                WidgetsBinding.instance.lifecycleState ==
                    AppLifecycleState.resumed,
          );
      ref
          .read(updateControllerProvider.notifier)
          .checkOnLaunch(
            _resolveRootOverlayContext,
            isTransientRoute: _isTransientRoute,
          );
      unawaited(_bootstrapNotifications());
      unawaited(_bootstrapHomeWidgets());
    });
  }

  Future<void> _bootstrapHomeWidgets() async {
    final widgetSync = ref.read(dearlyHomeWidgetSyncProvider);
    if (!widgetSync.isSupported) return;

    final initialUri = await widgetSync.getInitialLaunchUri();
    if (mounted && initialUri != null) {
      _handleWidgetLaunchUri(initialUri);
    }

    _widgetClickSub?.cancel();
    _widgetClickSub = widgetSync.widgetClickStream.listen((uri) {
      if (mounted && uri != null) {
        _handleWidgetLaunchUri(uri);
      }
    });
  }

  void _handleWidgetLaunchUri(Uri uri) {
    final route = DearlyHomeWidgetPayloads.parseLaunchRoute(uri);
    if (route == null) return;
    _pendingNotificationTarget = NotificationRouteTarget(route: route);
    _flushPendingNotificationRoute();
  }

  void _syncMoodWidgetFromProviders() {
    final widgetSync = ref.read(dearlyHomeWidgetSyncProvider);
    if (!widgetSync.isSupported) return;
    final session = ref.read(coupleSessionProvider).asData?.value;
    if (session == null || !session.isPaired) return;
    final me = session.profile;
    final partner = session.partnerProfile;
    final couple = session.couple;
    final myUserId = me?.id;
    final partnerUserId =
        partner?.id ??
        (myUserId != null ? couple?.partnerIdFor(myUserId) : null);
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'Your Partner';
    final statuses =
        ref.read(coupleStatusesProvider).asData?.value ??
        const <PartnerStatus>[];
    PartnerStatus? partnerStatus;
    for (final status in statuses) {
      if (partnerUserId != null && status.userId == partnerUserId) {
        partnerStatus = status;
        break;
      } else if (partnerStatus == null && status.userId != myUserId) {
        partnerStatus = status;
      }
    }
    final countdowns =
        ref.read(coupleCountdownsProvider).asData?.value ??
        const <CoupleCountdown>[];
    unawaited(
      widgetSync.syncMoodWidget(
        partnerName: partnerName,
        partnerStatus: partnerStatus,
        countdowns: countdowns,
        anniversaryDate: couple?.anniversaryDate,
        celebrateMonthsary: couple?.celebrateMonthsary ?? false,
      ),
    );
  }

  void _syncNoteWidgetFromProviders() {
    final widgetSync = ref.read(dearlyHomeWidgetSyncProvider);
    if (!widgetSync.isSupported) return;
    final session = ref.read(coupleSessionProvider).asData?.value;
    if (session == null || !session.isPaired) return;
    final me = session.profile;
    final partner = session.partnerProfile;
    final myName = (me?.nickname?.isNotEmpty ?? false) ? me!.nickname! : 'You';
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'Your Partner';
    final notes =
        ref.read(loveNotesProvider).asData?.value ?? const <LoveNote>[];
    unawaited(
      widgetSync.syncNoteWidget(
        latestNote: notes.isNotEmpty ? notes.first : null,
        myUserId: me?.id,
        myName: myName,
        partnerName: partnerName,
      ),
    );
  }

  void _syncPetWidgetFromProviders(CouplePet? pet) {
    final widgetSync = ref.read(dearlyHomeWidgetSyncProvider);
    if (!widgetSync.isSupported) return;
    final session = ref.read(coupleSessionProvider).asData?.value;
    if (session == null || !session.isPaired) return;
    unawaited(widgetSync.syncPetWidget(pet: pet));
  }

  Future<void> _bootstrapNotifications() async {
    final service = ref.read(notificationServiceProvider);
    await service.initialize(onNotificationTap: _handleNotificationPayload);
    if (!mounted) return;

    final launchPayload = await service.getLaunchNotificationPayload();
    if (mounted && launchPayload != null) {
      _handleNotificationPayload(launchPayload);
    }

    final prefs = ref.read(devicePreferencesProvider);
    if (prefs.notificationsEnabled) {
      await service.scheduleSweetNudges(
        frequency: prefs.nudgeFrequency,
        quietStartHour: prefs.quietStartHour,
        quietEndHour: prefs.quietEndHour,
        enabled: true,
      );
      final couple = ref.read(coupleSessionProvider).asData?.value.couple;
      if (couple != null && couple.celebrateMonthsary) {
        await service.scheduleMonthsaryReminders(
          anniversaryDate: couple.anniversaryDate,
          celebrateMonthsary: true,
          quietStartHour: prefs.quietStartHour,
          quietEndHour: prefs.quietEndHour,
          enabled: true,
        );
      }
      final pet = ref.read(couplePetProvider).asData?.value;
      if (pet != null) {
        await service.syncPetCareNotifications(pet, prefs);
      }
    }
  }

  @override
  void dispose() {
    unawaited(_widgetClickSub?.cancel());
    WidgetsBinding.instance.removeObserver(_lifecycleObserver);
    _routerListenable?.removeListener(_onRouteChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(coupleSessionProvider, (_, _) {
      _syncMoodWidgetFromProviders();
      _syncNoteWidgetFromProviders();
      _syncPetWidgetFromProviders(ref.read(couplePetProvider).asData?.value);
    });
    ref.listen(coupleStatusesProvider, (_, _) {
      _syncMoodWidgetFromProviders();
    });
    ref.listen(coupleCountdownsProvider, (_, _) {
      _syncMoodWidgetFromProviders();
    });
    ref.listen(loveNotesProvider, (_, _) {
      _syncNoteWidgetFromProviders();
    });
    ref.listen(couplePetProvider, (_, next) {
      if (next.hasValue) {
        _syncPetWidgetFromProviders(next.value);
      }
    });
    ref.listen(treatAwardsProvider, (_, _) {
      final overlay = _resolveRootOverlayContext();
      if (overlay == null) return;
      final palette = overlay.dearlyPalette;
      ScaffoldMessenger.of(overlay).showSnackBar(
        SnackBar(
          content: Text(
            '+1 Peach Treat earned 🍑',
            textAlign: TextAlign.center,
            style: Theme.of(overlay).textTheme.labelLarge
                ?.copyWith(color: palette.emphasis),
          ),
          backgroundColor: palette.surfaceSoft,
          shape: StadiumBorder(side: BorderSide(color: palette.cardBorder)),
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
        snackBarAnimationStyle: overlay.reduceMotion
            ? AnimationStyle.noAnimation
            : null,
      );
    });
    final activeTheme = ref.watch(themeControllerProvider);
    final quality = ref.watch(graphicsQualityProvider);
    final cardCornerStyle = ref.watch(cardCornerStyleProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Peachytwo Dearly',
      debugShowCheckedModeBanner: false,
      theme: activeTheme.toThemeData(
        graphicsQuality: quality,
        hapticsEnabled: ref.watch(
          devicePreferencesProvider.select((p) => p.hapticsEnabled),
        ),
        cardCornerStyle: cardCornerStyle,
      ),
      themeAnimationDuration: Duration.zero,
      routerConfig: router,
      builder: (context, child) =>
          PinLockGate(child: child ?? const SizedBox.shrink()),
    );
  }
}
