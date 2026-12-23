import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/notifications/notification_models.dart';
import '../../../../core/notifications/notification_providers.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../onboarding/presentation/couple_state_provider.dart';

/// Foreground feedback lives above the router so it follows the user across
/// tabs and Settings. The PIN gate unmounts this widget while locked.
class LiveNotificationBanner extends ConsumerStatefulWidget {
  const LiveNotificationBanner({super.key});

  @override
  ConsumerState<LiveNotificationBanner> createState() =>
      _LiveNotificationBannerState();
}

class _LiveNotificationBannerState
    extends ConsumerState<LiveNotificationBanner> {
  CoupleNotification? _event;
  Timer? _expiry;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onInactive: _clear);
  }

  void _clear() {
    _expiry?.cancel();
    if (_event != null) setState(() => _event = null);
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
    ref.listen(coupleNotificationsProvider, (previous, next) {
      final old = previous?.asData?.value;
      final items = next.asData?.value;
      // Realtime inserts prepend a single row. Ignore hydration, read
      // updates and replacement snapshots from pull-to-refresh.
      if (old == null ||
          items == null ||
          items.length != old.length + 1 ||
          (old.isNotEmpty && !identical(old.first, items[1]))) {
        return;
      }
      final item = items.first;
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          item.isRead ||
          item.coupleId != session.couple?.id ||
          item.recipientId != session.profile?.id ||
          item.senderId == session.profile?.id ||
          item.type == CoupleNotificationType.unlinkCompleted) {
        return;
      }
      _expiry?.cancel();
      setState(() => _event = item);
      _expiry = Timer(const Duration(seconds: 4), _clear);
    });

    final item = _event;
    if (item == null ||
        item.coupleId != session.couple?.id ||
        item.recipientId != session.profile?.id) {
      return const SizedBox.shrink();
    }
    final text = Theme.of(context).textTheme;
    final banner = Material(
      type: MaterialType.transparency,
      child: Semantics(
        liveRegion: true,
        child: PastelCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Text(item.type.emoji, style: const TextStyle(fontSize: 24)),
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
                    Text(
                      item.body,
                      style: text.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: context.reduceMotion
                  ? banner
                  : banner
                        .animate(key: ValueKey(item.id))
                        .slideY(
                          begin: -1.25,
                          end: 0,
                          duration: 360.ms,
                          curve: Curves.easeOutCubic,
                        )
                        .fadeIn(duration: 220.ms)
                        .fadeOut(delay: 3600.ms, duration: 300.ms),
            ),
          ),
        ),
      ),
    );
  }
}
