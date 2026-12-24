import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/notifications/notification_models.dart';
import '../../../../core/notifications/notification_providers.dart';
import '../../../../core/theme/dearly_theme.dart';

class MomentsInboxSheet extends ConsumerWidget {
  const MomentsInboxSheet({super.key, required this.onOpenUnlink});
  final VoidCallback onOpenUnlink;

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onOpenUnlink,
  }) => showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: context.sheetMotion,
    isScrollControlled: true,
    showDragHandle: true,
    useRootNavigator: true,
    builder: (_) => MomentsInboxSheet(onOpenUnlink: onOpenUnlink),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(coupleNotificationsProvider);
    final unread = ref.watch(unreadNotificationCountProvider);
    final items = feed.asData?.value ?? const <CoupleNotification>[];
    final readCount = items.where((n) => n.isRead).length;
    final controller = ref.read(coupleNotificationsProvider.notifier);
    final text = Theme.of(context).textTheme;

    Future<void> markRead([CoupleNotification? item]) async {
      try {
        if (item == null) {
          await controller.markAllAsRead();
        } else if (!item.isRead) {
          await controller.markAsRead(item.id);
        }
      } catch (_) {
        await controller.refresh();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Couldn’t save read status. Please try again.'),
            ),
          );
        }
      }
    }

    Future<void> clearRead() async {
      try {
        await controller.clearReadNotifications();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Couldn’t clear read notifications right now.'),
            ),
          );
        }
      }
    }

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .74,
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          shrinkWrap: true,
          children: [
            Text('Little Moments Inbox', style: text.titleLarge),
            if (unread > 0 || readCount > 0) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    unread > 0 ? '$unread unread' : 'All caught up 💕',
                    style: unread > 0 ? text.titleSmall : text.bodySmall,
                  ),
                  if (unread > 0)
                    TextButton(
                      onPressed: () => markRead(),
                      child: const Text('Mark all read'),
                    ),
                  if (readCount > 0)
                    TextButton.icon(
                      onPressed: clearRead,
                      icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                      label: const Text('Clear Read'),
                    ),
                ],
              ),
              if (unread > 0)
                Text(
                  'Tap or swipe a moment to mark it as read.',
                  style: text.bodySmall,
                ),
            ] else if (feed.hasValue)
              Text('All caught up 💕', style: text.bodySmall),
            const SizedBox(height: 16),
            if (feed.hasError)
              OutlinedButton(
                onPressed: controller.refresh,
                child: const Text('Retry loading moments'),
              )
            else if (!feed.hasValue)
              const Center(child: CircularProgressIndicator())
            else if (items.isEmpty) ...[
              const Text(
                '🍑',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 36),
              ),
              const SizedBox(height: 10),
              Text(
                'Quiet & cozy right now',
                style: text.titleMedium,
                textAlign: TextAlign.center,
              ),
              Text(
                'Your partner’s boops, messages, and comments will appear here.',
                style: text.bodySmall,
                textAlign: TextAlign.center,
              ),
            ] else
              for (final item in items)
                _MomentTile(
                  key: ValueKey(item.id),
                  item: item,
                  markRead: () => markRead(item),
                  onTap: () {
                    markRead(item);
                    if (item.type == CoupleNotificationType.unlinkRequest) {
                      Navigator.of(context).pop();
                      onOpenUnlink();
                      return;
                    }
                    final target = NotificationDeepLink.fromNotification(item);
                    final router = GoRouter.maybeOf(context);
                    if (target != null && router != null) {
                      Navigator.of(context).pop();
                      final loc = target.toLocation();
                      if (target.isShellTabRoute) {
                        router.go(loc);
                      } else {
                        router.push(loc);
                      }
                    }
                  },
                ),
          ],
        ),
      ),
    );
  }
}

class _MomentTile extends StatelessWidget {
  const _MomentTile({
    super.key,
    required this.item,
    required this.markRead,
    required this.onTap,
  });
  final CoupleNotification item;
  final VoidCallback markRead;
  final VoidCallback onTap;

  String get _timestamp {
    final time = item.createdAt.toLocal();
    final elapsed = DateTime.now().difference(time);
    if (elapsed.inMinutes < 1) return 'Just now';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}m ago';
    if (elapsed.inDays < 1) return '${elapsed.inHours}h ago';
    if (elapsed.inDays < 7) return '${elapsed.inDays}d ago';
    return '${time.month}/${time.day}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(20);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey(item.id),
        direction: item.isRead
            ? DismissDirection.none
            : DismissDirection.horizontal,
        movementDuration: Duration(
          milliseconds: context.reduceMotion ? 80 : 200,
        ),
        background: Container(
          decoration: BoxDecoration(color: p.surfaceSoft, borderRadius: radius),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 2; i++)
                Icon(Icons.mark_email_read_outlined, color: p.emphasis),
            ],
          ),
        ),
        confirmDismiss: (_) async {
          markRead();
          return false; // Reading a moment keeps it in the inbox.
        },
        child: Material(
          color: item.isRead ? p.background : p.surfaceSoft,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: item.isRead ? p.cardBorder : p.primary,
              width: 1.2,
            ),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: p.cardSurface,
                    child: Text(
                      item.type.emoji,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          children: [
                            Text(
                              item.type.label,
                              style: text.labelMedium?.copyWith(
                                color: p.emphasis,
                              ),
                            ),
                            Text(_timestamp, style: text.bodySmall),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(item.title, style: text.titleSmall),
                        Text(item.body, style: text.bodySmall),
                      ],
                    ),
                  ),
                  if (!item.isRead)
                    Icon(
                      Icons.circle,
                      size: 10,
                      color: p.primaryDeep,
                      semanticLabel: 'Unread',
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
