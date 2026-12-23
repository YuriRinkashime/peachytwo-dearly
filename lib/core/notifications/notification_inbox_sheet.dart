import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';
import 'notification_models.dart';
import 'notification_providers.dart';

class NotificationInboxSheet extends ConsumerWidget {
  const NotificationInboxSheet({super.key, this.onOpenUnlink});

  final VoidCallback? onOpenUnlink;

  static Future<void> show(
    BuildContext context, {
    VoidCallback? onOpenUnlink,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => NotificationInboxSheet(onOpenUnlink: onOpenUnlink),
    );
  }

  String _relativeTime(DateTime utcTime) {
    final diff = DateTime.now().toUtc().difference(utcTime);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    final local = utcTime.toLocal();
    return '${local.month}/${local.day}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(coupleNotificationsProvider);
    final items = notificationsAsync.asData?.value ?? const <CoupleNotification>[];
    final unreadCount = items.where((n) => !n.isRead).length;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Little Moments Inbox', style: text.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          unreadCount > 0
                              ? '$unreadCount unread from your space'
                              : 'All caught up 💕',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (unreadCount > 0)
                    TextButton(
                      onPressed: () => ref
                          .read(coupleNotificationsProvider.notifier)
                          .markAllAsRead(),
                      child: const Text('Mark all read'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: palette.surfaceSoft,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Text('🍑', style: TextStyle(fontSize: 26)),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Quiet & cozy right now',
                        style: text.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Boops, gentle check-ins, and partner activity will appear here.',
                        style: text.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () async {
                          if (!item.isRead) {
                            await ref
                                .read(coupleNotificationsProvider.notifier)
                                .markAsRead(item.id);
                          }
                          if (!context.mounted) return;
                          if (item.type ==
                                  CoupleNotificationType.unlinkRequest &&
                              onOpenUnlink != null) {
                            Navigator.of(context).pop();
                            onOpenUnlink!();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: item.isRead
                                ? palette.background
                                : palette.surfaceSoft.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: item.isRead
                                  ? palette.cardBorder
                                  : palette.primary.withValues(alpha: 0.55),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: palette.cardSurface,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: palette.cardBorder),
                                ),
                                alignment: Alignment.center,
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
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.title,
                                            style: text.titleSmall?.copyWith(
                                              fontWeight: item.isRead
                                                  ? FontWeight.w600
                                                  : FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _relativeTime(item.createdAt),
                                          style: text.bodySmall?.copyWith(
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(item.body, style: text.bodySmall),
                                  ],
                                ),
                              ),
                              if (!item.isRead) ...[
                                const SizedBox(width: 8),
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: palette.primaryDeep,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
