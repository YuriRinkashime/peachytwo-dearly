import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../preferences/device_preferences_provider.dart';
import '../theme/dearly_theme.dart';

/// Shared dismissible helper/guide tip banner persisted locally via
/// `SharedPreferences` (resettable from Settings -> "Show Tips Again").
class DismissibleTipBanner extends ConsumerWidget {
  const DismissibleTipBanner({
    super.key,
    required this.tipId,
    required this.text,
    this.icon = Icons.tips_and_updates_outlined,
    this.margin = EdgeInsets.zero,
  });

  final String tipId;
  final String text;
  final IconData icon;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dismissed = ref.watch(
      devicePreferencesProvider.select((p) => p.isTipDismissed(tipId)),
    );
    if (dismissed) return const SizedBox.shrink();

    final p = context.dearlyPalette;
    return Padding(
      padding: margin,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
          color: p.surfaceSoft.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.cardBorder, width: 1.1),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: p.emphasis),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  color: p.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Dismiss tip',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: p.textSecondary,
              ),
              onPressed: () {
                ref.read(devicePreferencesProvider.notifier)
                  ..hapticSelection()
                  ..dismissTip(tipId);
              },
            ),
          ],
        ),
      ),
    );
  }
}
