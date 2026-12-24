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
import 'features/auth/presentation/auth_controller.dart';
import 'features/onboarding/presentation/couple_state_provider.dart';
import 'features/pet/presentation/pet_providers.dart';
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

class DearlyApp extends ConsumerStatefulWidget {
  const DearlyApp({super.key});

  @override
  ConsumerState<DearlyApp> createState() => _DearlyAppState();
}

class _DearlyAppState extends ConsumerState<DearlyApp>
    with WidgetsBindingObserver {
  Listenable? _routerListenable;
  NotificationRouteTarget? _pendingNotificationTarget;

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

  void _onRouteChanged() {
    if (!mounted || _isTransientRoute()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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
    WidgetsBinding.instance.addObserver(this);
    final routerDelegate = ref.read(appRouterProvider).routerDelegate;
    _routerListenable = routerDelegate;
    routerDelegate.addListener(_onRouteChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(updateControllerProvider.notifier)
          .checkOnLaunch(
            _resolveRootOverlayContext,
            isTransientRoute: _isTransientRoute,
          );
      unawaited(_bootstrapNotifications());
    });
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
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      ref.read(pinLockControllerProvider.notifier).lockIfEnabled();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _routerListenable?.removeListener(_onRouteChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Peachytwo Dearly',
      debugShowCheckedModeBanner: false,
      theme: activeTheme.toThemeData(
        graphicsQuality: quality,
        hapticsEnabled: ref.watch(
          devicePreferencesProvider.select((p) => p.hapticsEnabled),
        ),
      ),
      themeAnimationDuration: Duration.zero,
      routerConfig: router,
      builder: (context, child) =>
          PinLockGate(child: child ?? const SizedBox.shrink()),
    );
  }
}
