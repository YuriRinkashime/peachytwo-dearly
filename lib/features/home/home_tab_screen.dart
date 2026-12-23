import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/dearly_theme.dart';
import '../../core/updater/update_service.dart';
import '../../core/updater/update_sheet.dart';
import '../../core/widgets/pastel_card.dart';
import '../auth/presentation/auth_controller.dart';
import '../onboarding/domain/couple_models.dart';
import '../onboarding/presentation/couple_state_provider.dart';
import 'home_placeholder_screen.dart';

class HomeTabScreen extends ConsumerStatefulWidget {
  const HomeTabScreen({super.key});

  @override
  ConsumerState<HomeTabScreen> createState() => _HomeTabScreenState();
}

class _HomeTabScreenState extends ConsumerState<HomeTabScreen> {
  bool _checkingUpdate = false;
  bool _manualUpdate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkForUpdates();
    });
  }

  Future<void> _checkForUpdates({bool manual = false}) async {
    if (manual) setState(() => _manualUpdate = true);
    if (_checkingUpdate) return;
    _checkingUpdate = true;
    AppUpdate? update;
    var message = 'You’re all caught up! No new release is available yet.';
    try {
      update = await ref.read(updateServiceProvider).checkForUpdate();
    } catch (_) {
      message = 'Couldn’t check for updates. Please try again in a bit.';
    }
    if (!mounted) return;
    _checkingUpdate = false;
    final showFeedback = _manualUpdate;
    if (_manualUpdate) setState(() => _manualUpdate = false);
    if (update != null) {
      await UpdateSheet.show(context, update);
    } else if (showFeedback) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _selectTheme(DearlyThemeId themeId) async {
    try {
      await ref.read(coupleSessionProvider.notifier).updateTheme(themeId);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Previewed locally, but couldn’t save theme to cloud.'),
          ),
        );
    }
  }

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final activeTheme = ref.watch(themeControllerProvider);
    final versionAsync = ref.watch(appVersionProvider);
    final versionText = versionAsync.maybeWhen(
      data: (v) => 'v$v',
      orElse: () => 'v$kFallbackVersion',
    );
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final me = session?.profile;
    final partner = session?.partnerProfile;
    final couple = session?.couple;

    final myName = (me?.nickname?.isNotEmpty ?? false) ? me!.nickname! : 'You';
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'Your Partner';
    final myAvatar = AvatarPreset.fromStorageValue(me?.avatarUrl);
    final partnerAvatar = AvatarPreset.fromStorageValue(partner?.avatarUrl);

    int? daysTogether;
    if (couple?.anniversaryDate != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final anniv = DateTime(
        couple!.anniversaryDate!.year,
        couple.anniversaryDate!.month,
        couple.anniversaryDate!.day,
      );
      final diff = today.difference(anniv).inDays;
      if (diff >= 0) daysTogether = diff + 1;
    }

    return DearlyBackground(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Peachytwo Dearly', style: text.headlineSmall),
                      const SizedBox(height: 2),
                      Text(
                        'Your private space for two',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                VersionPillBadge(versionLabel: versionText),
              ],
            ),
            const SizedBox(height: 20),
            PastelCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _AvatarBubble(preset: myAvatar, label: myName),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: palette.surfaceSoft,
                            shape: BoxShape.circle,
                            border: Border.all(color: palette.cardBorder),
                          ),
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 20,
                            color: palette.primaryDeep,
                          ),
                        ),
                      ),
                      _AvatarBubble(preset: partnerAvatar, label: partnerName),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (couple != null) ...[
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        VersionPillBadge(
                          versionLabel:
                              '${couple.coupleType.emoji} ${couple.coupleType.label}',
                        ),
                        if (daysTogether != null)
                          VersionPillBadge(
                            versionLabel: 'Day $daysTogether together',
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    'Welcome home, $myName & $partnerName!',
                    textAlign: TextAlign.center,
                    style: text.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your 1-partner cloud space is paired and protected. Explore your tabs below as new features arrive.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium,
                  ),
                ],
              ),
            )
                .animate()
                .fadeIn(duration: 360.ms, curve: Curves.easeOutCubic)
                .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
            const SizedBox(height: 16),
            PastelCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Theme & Settings', style: text.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Switch your personal theme anytime.',
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final themeOption in DearlyThemeId.values)
                        ChoiceChip(
                          label: Text(themeOption.label),
                          selected: activeTheme == themeOption,
                          onSelected: (_) => _selectTheme(themeOption),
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
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.surfaceSoft,
                      foregroundColor: palette.textPrimary,
                    ),
                    onPressed: _manualUpdate
                        ? null
                        : () => _checkForUpdates(manual: true),
                    icon: const Icon(Icons.system_update_rounded, size: 18),
                    label: Text(
                      _manualUpdate ? 'Checking…' : 'Check for Updates',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _signOut,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Sign Out'),
                  ),
                ],
              ),
            )
                .animate(delay: 90.ms)
                .fadeIn(duration: 360.ms, curve: Curves.easeOutCubic)
                .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
          ],
        ),
      ),
    );
  }
}

class _AvatarBubble extends StatelessWidget {
  const _AvatarBubble({
    required this.preset,
    required this.label,
  });

  final AvatarPreset preset;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: preset.tint,
            shape: BoxShape.circle,
            border: Border.all(color: palette.cardBorder, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Text(preset.emoji, style: const TextStyle(fontSize: 30)),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 100),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    );
  }
}
