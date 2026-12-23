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
import 'domain/dashboard_models.dart';
import 'home_placeholder_screen.dart';
import 'presentation/dashboard_providers.dart';
import 'presentation/widgets/countdown_section.dart';
import 'presentation/widgets/home_settings_sheet.dart';
import 'presentation/widgets/love_notes_section.dart';
import 'presentation/widgets/mood_status_section.dart';
import 'presentation/widgets/shared_list_section.dart';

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
      _showSnack(message);
    }
  }

  Future<void> _selectTheme(DearlyThemeId themeId) async {
    try {
      await ref.read(coupleSessionProvider.notifier).updateTheme(themeId);
    } catch (_) {
      if (!mounted) return;
      _showSnack('Previewed locally, but couldn’t save theme to cloud.');
    }
  }

  Future<void> _signOut() async {
    await ref.read(authControllerProvider.notifier).signOut();
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(coupleSessionProvider.notifier).refresh(),
      ref.read(coupleStatusesProvider.notifier).refresh(),
      ref.read(coupleCountdownsProvider.notifier).refresh(),
      ref.read(loveNotesProvider.notifier).refresh(),
      ref.read(sharedListProvider.notifier).refresh(),
    ]);
  }

  Future<void> _runSafe(
    Future<void> Function() action,
    String errorMessage,
  ) async {
    try {
      await action();
    } catch (_) {
      if (mounted) _showSnack(errorMessage);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _entrance(Widget child, {required bool reduceMotion, int delayMs = 0}) {
    if (reduceMotion) return child;
    return child
        .animate(delay: delayMs.ms)
        .fadeIn(duration: 340.ms, curve: Curves.easeOutCubic)
        .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final versionAsync = ref.watch(appVersionProvider);
    final versionText = versionAsync.maybeWhen(
      data: (v) => 'v$v',
      orElse: () => 'v$kFallbackVersion',
    );
    final statuses =
        ref.watch(coupleStatusesProvider).asData?.value ?? const <PartnerStatus>[];
    final countdowns =
        ref.watch(coupleCountdownsProvider).asData?.value ??
        const <CoupleCountdown>[];
    final loveNotes =
        ref.watch(loveNotesProvider).asData?.value ?? const <LoveNote>[];
    final listItems =
        ref.watch(sharedListProvider).asData?.value ?? const <SharedListItem>[];

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final me = session?.profile;
    final partner = session?.partnerProfile;
    final couple = session?.couple;

    final myUserId = me?.id;
    final partnerUserId =
        partner?.id ?? (myUserId != null ? couple?.partnerIdFor(myUserId) : null);

    final myName = (me?.nickname?.isNotEmpty ?? false) ? me!.nickname! : 'You';
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'Your Partner';
    final myAvatar = AvatarPreset.fromStorageValue(me?.avatarUrl);
    final partnerAvatar = AvatarPreset.fromStorageValue(partner?.avatarUrl);

    PartnerStatus? myStatus;
    PartnerStatus? partnerStatus;
    for (final status in statuses) {
      if (myUserId != null && status.userId == myUserId) {
        myStatus = status;
      } else if (partnerUserId != null && status.userId == partnerUserId) {
        partnerStatus = status;
      } else if (partnerStatus == null && status.userId != myUserId) {
        partnerStatus = status;
      }
    }

    return DearlyBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: palette.primaryDeep,
          backgroundColor: palette.cardSurface,
          onRefresh: _refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 112),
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
                          '$myName & $partnerName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Tooltip(
                    message: 'Settings & Theme',
                    child: Material(
                      color: palette.cardSurface,
                      shape: CircleBorder(
                        side: BorderSide(color: palette.cardBorder, width: 1.2),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => HomeSettingsSheet.show(
                          context,
                          versionText: versionText,
                          checkingUpdate: _manualUpdate,
                          coupleType: couple?.coupleType,
                          onSelectTheme: _selectTheme,
                          onCheckForUpdates: () =>
                              _checkForUpdates(manual: true),
                          onSignOut: _signOut,
                        ),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            Icons.tune_rounded,
                            size: 22,
                            color: palette.emphasis,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _entrance(
                MoodStatusSection(
                  myName: myName,
                  partnerName: partnerName,
                  myAvatar: myAvatar,
                  partnerAvatar: partnerAvatar,
                  myStatus: myStatus,
                  partnerStatus: partnerStatus,
                  onUpdateMyStatus: (mood, note) => ref
                      .read(coupleStatusesProvider.notifier)
                      .setMyStatus(mood: mood, statusNote: note),
                ),
                reduceMotion: reduceMotion,
              ),
              const SizedBox(height: 16),
              _entrance(
                CountdownSection(
                  coupleType: couple?.coupleType ?? CoupleType.dating,
                  anniversaryDate: couple?.anniversaryDate,
                  countdowns: countdowns,
                  onAddCountdown: ({
                    required title,
                    required targetDate,
                    required iconEmoji,
                    required isPrimary,
                  }) => ref
                      .read(coupleCountdownsProvider.notifier)
                      .addCountdown(
                        title: title,
                        targetDate: targetDate,
                        iconEmoji: iconEmoji,
                        isPrimary: isPrimary,
                      ),
                  onEditCountdown: ({
                    required id,
                    required title,
                    required targetDate,
                    required iconEmoji,
                    required isPrimary,
                  }) => ref
                      .read(coupleCountdownsProvider.notifier)
                      .editCountdown(
                        id: id,
                        title: title,
                        targetDate: targetDate,
                        iconEmoji: iconEmoji,
                        isPrimary: isPrimary,
                      ),
                  onDeleteCountdown: (id) => ref
                      .read(coupleCountdownsProvider.notifier)
                      .removeCountdown(id),
                ),
                reduceMotion: reduceMotion,
                delayMs: 60,
              ),
              const SizedBox(height: 16),
              _entrance(
                LoveNotesSection(
                  myUserId: myUserId,
                  myName: myName,
                  partnerName: partnerName,
                  notes: loveNotes,
                  onCreateNote: (content, tint) => ref
                      .read(loveNotesProvider.notifier)
                      .postNote(content: content, paperTint: tint),
                  onToggleHeart: (note) => _runSafe(
                    () => ref.read(loveNotesProvider.notifier).toggleHeart(note),
                    'Couldn’t update heart reaction right now.',
                  ),
                  onDeleteNote: (id) => _runSafe(
                    () => ref.read(loveNotesProvider.notifier).deleteNote(id),
                    'Couldn’t delete note right now.',
                  ),
                ),
                reduceMotion: reduceMotion,
                delayMs: 120,
              ),
              const SizedBox(height: 16),
              _entrance(
                SharedListSection(
                  items: listItems,
                  onAddItem: (title, category) => ref
                      .read(sharedListProvider.notifier)
                      .addItem(title: title, category: category),
                  onToggleItem: (item) => _runSafe(
                    () => ref.read(sharedListProvider.notifier).toggleItem(item),
                    'Couldn’t update item right now.',
                  ),
                  onDeleteItem: (id) => _runSafe(
                    () => ref.read(sharedListProvider.notifier).deleteItem(id),
                    'Couldn’t remove item right now.',
                  ),
                  onClearCompleted: () => _runSafe(
                    () => ref.read(sharedListProvider.notifier).clearCompleted(),
                    'Couldn’t clear completed items right now.',
                  ),
                ),
                reduceMotion: reduceMotion,
                delayMs: 180,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
