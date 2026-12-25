import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../onboarding/domain/couple_models.dart';

class HomeSettingsSheet extends ConsumerWidget {
  const HomeSettingsSheet({
    super.key,
    required this.versionText,
    required this.checkingUpdate,
    required this.coupleType,
    required this.onSelectTheme,
    required this.onCheckForUpdates,
    required this.onSignOut,
  });

  final String versionText;
  final bool checkingUpdate;
  final CoupleType? coupleType;
  final Future<void> Function(DearlyThemeId themeId) onSelectTheme;
  final Future<void> Function() onCheckForUpdates;
  final Future<void> Function() onSignOut;

  static Future<void> show(
    BuildContext context, {
    required String versionText,
    required bool checkingUpdate,
    required CoupleType? coupleType,
    required Future<void> Function(DearlyThemeId themeId) onSelectTheme,
    required Future<void> Function() onCheckForUpdates,
    required Future<void> Function() onSignOut,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => HomeSettingsSheet(
        versionText: versionText,
        checkingUpdate: checkingUpdate,
        coupleType: coupleType,
        onSelectTheme: onSelectTheme,
        onCheckForUpdates: onCheckForUpdates,
        onSignOut: onSignOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTheme = ref.watch(themeControllerProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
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
                      Text('Cozy Settings', style: text.titleLarge),
                      const SizedBox(height: 2),
                      Text(
                        coupleType != null
                            ? '${coupleType!.emoji} ${coupleType!.label} space'
                            : 'Your private space for two',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                VersionPillBadge(versionLabel: versionText),
              ],
            ),
            const SizedBox(height: 22),
            Text('Personal Theme', style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Your color mood updates just for your device.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final themeOption in DearlyThemeId.values)
                  ChoiceChip(
                    label: Text(themeOption.label),
                    selected: activeTheme == themeOption,
                    onSelected: (_) => onSelectTheme(themeOption),
                    avatar: CircleAvatar(
                      radius: 8,
                      backgroundColor: themeOption.palette.primary,
                    ),
                    selectedColor: palette.surfaceSoft,
                    side: BorderSide(
                      color: activeTheme == themeOption
                          ? palette.primary
                          : palette.cardBorder,
                    ),
                    shape: const StadiumBorder(),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: palette.surfaceSoft,
                foregroundColor: palette.textPrimary,
              ),
              onPressed: checkingUpdate
                  ? null
                  : () async {
                      Navigator.of(context).pop();
                      await onCheckForUpdates();
                    },
              icon: const Icon(Icons.system_update_rounded, size: 18),
              label: Text(checkingUpdate ? 'Checking…' : 'Check for Updates'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await onSignOut();
              },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sign Out'),
            ),
          ],
        ),
      ),
    );
  }
}
