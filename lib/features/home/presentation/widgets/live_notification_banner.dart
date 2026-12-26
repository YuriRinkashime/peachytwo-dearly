import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/dearly_icons.dart';
import '../../../../core/notifications/notification_models.dart';
import '../../../../core/notifications/notification_providers.dart';
import '../../../../core/notifications/notification_service.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/dearly_theme.dart';

import '../../../onboarding/presentation/couple_state_provider.dart';

/// Foreground feedback lives above the router so it follows the user across
/// tabs and Settings. The PIN gate unmounts this widget while locked.
///
/// Tapping the banner immediately marks the notification read, dismisses the
/// banner, and navigates directly via [NotificationDeepLink].
class LiveNotificationBanner extends ConsumerStatefulWidget {
  const LiveNotificationBanner({
    super.key,
    this.onNavigateTarget,
    this.displayDuration = const Duration(seconds: 4),
  });

  final ValueChanged<NotificationRouteTarget>? onNavigateTarget;
  final Duration displayDuration;

  @override
  ConsumerState<LiveNotificationBanner> createState() =>
      _LiveNotificationBannerState();
}

class _LiveNotificationBannerState
    extends ConsumerState<LiveNotificationBanner> {
  Timer? _expiry;
  String? _activeEventId;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onInactive: _dismiss);
  }

  void _dismiss() {
    _expiry?.cancel();
    _expiry = null;
    _activeEventId = null;
    if (mounted) {
      ref.read(inAppNotificationBannerProvider.notifier).dismiss();
    }
  }

  void _scheduleAutoDismiss(String id) {
    if (_activeEventId == id) return;
    _activeEventId = id;
    _expiry?.cancel();
    _expiry = Timer(widget.displayDuration, () {
      if (!mounted) return;
      _activeEventId = null;
      ref.read(inAppNotificationBannerProvider.notifier).dismiss(id);
    });
  }

  void _handleTap(CoupleNotification item) {
    context.selectionFeedback();
    _expiry?.cancel();
    _expiry = null;
    _activeEventId = null;
    ref.read(inAppNotificationBannerProvider.notifier).dismiss(item.id);
    unawaited(
      ref.read(coupleNotificationsProvider.notifier).markAsRead(item.id),
    );

    final target = NotificationDeepLink.fromNotification(item);
    if (target == null) return;

    if (widget.onNavigateTarget != null) {
      widget.onNavigateTarget!(target);
      return;
    }

    final router = ref.read(appRouterProvider);
    final location = target.toLocation();
    if (target.isShellTabRoute) {
      router.go(location);
    } else {
      router.push(location);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _expiry?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    if (session == null || !session.isPaired) {
      return const SizedBox.shrink();
    }

    // Keep `coupleNotificationsProvider` active and surface any fresh
    // single-row foreground prepend (e.g. Realtime insert or controller insert).
    ref.listen(coupleNotificationsProvider, (previous, next) {
      final old = previous?.asData?.value;
      final items = next.asData?.value;
      if (old == null ||
          items == null ||
          items.length != old.length + 1 ||
          (old.isNotEmpty && !identical(old.first, items[1]))) {
        return;
      }
      final item = items.first;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      final isResumed =
          lifecycle == null || lifecycle == AppLifecycleState.resumed;
      final inForeground = ref.read(isAppInForegroundProvider) && isResumed;
      final activeRoute = ref.read(activeRouteProvider);
      if (!inForeground ||
          item.coupleId != session.couple?.id ||
          item.recipientId != session.profile?.id) {
        return;
      }
      final channel = NotificationDeliveryPolicy.decide(
        notification: item,
        isAppInForeground: true,
        activeRoute: activeRoute,
        notificationsEnabled: true,
        currentUserId: session.profile?.id,
      );
      if (channel == IncomingNotificationChannel.inAppBanner) {
        ref.read(inAppNotificationBannerProvider.notifier).show(item);
      }
    });

    final item = ref.watch(inAppNotificationBannerProvider);
    if (item == null ||
        item.coupleId != session.couple?.id ||
        item.recipientId != session.profile?.id) {
      _expiry?.cancel();
      _expiry = null;
      _activeEventId = null;
      return const SizedBox.shrink();
    }

    _scheduleAutoDismiss(item.id);

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final high = context.ultraMotion;
    final banner = RepaintBoundary(
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          liveRegion: true,
          button: true,
          label: '${item.title}. ${item.body}. Tap to open.',
          child: Dismissible(
            key: ValueKey('banner-dismiss-${item.id}'),
            direction: DismissDirection.up,
            movementDuration: context.reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            resizeDuration: null,
            onDismissed: (_) => ref
                .read(inAppNotificationBannerProvider.notifier)
                .dismiss(item.id),
            child: CozyPressScale(
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  shadows: high ? palette.shadows : null,
                ),
                child: ClipPath(
                  clipper: const ShapeBorderClipper(shape: StadiumBorder()),
                  child: BackdropFilter(
                    enabled: high,
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Material(
                      color: palette.cardSurface.withValues(
                        alpha: high ? .85 : 1,
                      ),
                      shape: StadiumBorder(
                        side: BorderSide(color: palette.cardBorder, width: 1.2),
                      ),
                      child: InkWell(
                        key: ValueKey(
                          'live-notification-banner-tap-${item.id}',
                        ),
                        borderRadius: BorderRadius.circular(28),
                        onTap: () => _handleTap(item),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              DearlyIconBadge(
                                child: DearlyIcon(item.type.glyph),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: text.titleMedium,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.body,
                                      style: text.bodySmall,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: palette.emphasis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: context.reduceMotion
                ? banner
                : RepaintBoundary(
                    child: banner
                        .animate(key: ValueKey(item.id))
                        .slideY(
                          begin: -1.25,
                          end: 0,
                          duration: high ? 440.ms : 280.ms,
                          curve: context.motionCurve,
                        )
                        .fadeIn(duration: 170.ms),
                  ),
          ),
        ),
      ),
    );
  }
}
