import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/dearly_icons.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../chat/domain/chat_models.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../home/domain/dashboard_models.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../domain/pet_models.dart';
import 'pet_providers.dart';
import 'widgets/couple_pet_illustration.dart';
import 'widgets/cozy_room.dart';
import 'widgets/pet_minigame_sheet.dart';

class CouplePetScreen extends ConsumerStatefulWidget {
  const CouplePetScreen({super.key});

  @override
  ConsumerState<CouplePetScreen> createState() => _CouplePetScreenState();
}

class _CouplePetScreenState extends ConsumerState<CouplePetScreen> {
  PetSpecies _adoptSpecies = PetSpecies.peachCat;
  final _nameController = TextEditingController(text: 'Mochi');
  bool _busy = false;
  final Set<PetDailyWish> _claimingWishes = <PetDailyWish>{};
  bool _claimingAdventure = false;
  bool _justClaimedAdventure = false;
  (int, PetCareAction)? _reaction;
  Timer? _tickTimer;
  Timer? _bubbleTimer;
  String? _speechBubble;
  int _tapCount = 0;

  @override
  void initState() {
    super.initState();
    _tickTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _bubbleTimer?.cancel();
    _nameController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
        snackBarAnimationStyle: context.reduceMotion
            ? AnimationStyle.noAnimation
            : null,
      );
  }

  void _handleTapToPet(
    CouplePet pet, {
    required String? myUserId,
    required String partnerName,
  }) {
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    final line = CouplePetMath.tapSpeechBubble(
      pet,
      myUserId: myUserId,
      partnerName: partnerName,
      tapIndex: _tapCount,
    );
    _tapCount++;
    _react(PetCareAction.cuddle, line);
  }

  void _react(PetCareAction action, String line) {
    _bubbleTimer?.cancel();
    setState(() {
      _speechBubble = line;
      _reaction = ((_reaction?.$1 ?? 0) + 1, action);
    });
    _bubbleTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _speechBubble = null);
    });
  }

  Future<void> _adopt() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showSnack('Give your little buddy a sweet name first!');
      return;
    }
    if (_busy) return;
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    setState(() => _busy = true);
    try {
      await ref
          .read(couplePetProvider.notifier)
          .adoptOrRename(species: _adoptSpecies, name: name);
      _showSnack('Welcome home, $name! 🥚💕');
    } catch (_) {
      _showSnack('Couldn’t adopt your pet right now. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _renamePet(CouplePet pet) async {
    final controller = TextEditingController(text: pet.name);
    final newName = await showDearlyDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename Couple Pet'),
        content: TextField(
          controller: controller,
          maxLength: CouplePet.maxNameLength,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Pet name…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || newName.isEmpty || !mounted) return;
    try {
      await ref
          .read(couplePetProvider.notifier)
          .adoptOrRename(species: pet.species, name: newName);
      _showSnack('Renamed to $newName 💕');
    } catch (_) {
      _showSnack('Couldn’t rename pet right now.');
    }
  }

  Future<void> _care(CouplePet pet, PetCareAction action) async {
    if (_busy) return;
    final cooldown = CouplePetMath.remainingCooldownSeconds(pet, action);
    if (cooldown > 0) {
      _showSnack(
        '${pet.name} is resting — try ${action.label.toLowerCase()} again in ${CouplePetMath.formatCooldown(cooldown)}.',
      );
      return;
    }
    if (action == PetCareAction.feed && pet.treats < 1) {
      _showSnack(
        'Out of Peach Treats! Answer a Daily Question or write a Love Note to earn +1 🍑',
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final result = await ref.read(couplePetProvider.notifier).care(action);
      if (!mounted) return;
      if (!result.ok) {
        if (result.reason == 'no_treats') {
          _showSnack(
            'Need 1 Peach Treat to feed! Earn treats from Daily Questions & Love Notes 🍑',
          );
        } else {
          _showSnack(
            '${pet.name} is still cozy — ready again in ${CouplePetMath.formatCooldown(result.retryAfterSeconds)}.',
          );
        }
        return;
      }
      ref.read(devicePreferencesProvider.notifier).hapticLight();
      _react(action, switch (action) {
        PetCareAction.feed => 'Yummy Peach Treat! 🍑✨',
        PetCareAction.cuddle => 'Warmest hugs ever! 💕',
        PetCareAction.play => 'Wheee! Let’s play again soon! 🧶',
        PetCareAction.tuckIn => 'Sweet dreams… Zzz 🌙',
      });
      if (result.evolved) {
        _showSnack(
          '✨ ${pet.name} evolved into a ${result.pet?.stage.label ?? 'new stage'}! (+${result.xpGained} XP)',
        );
      } else {
        _showSnack(
          '${action.emoji} ${pet.name} loved that! (+${result.xpGained} XP)',
        );
      }
    } catch (_) {
      _showSnack('Couldn’t reach your pet right now. Try again in a moment.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleAccessory(CouplePet pet, PetAccessory accessory) async {
    if (!pet.ownsAccessory(accessory)) {
      if (accessory.isShopOutfit) {
        await _openDecorShop(pet, initialTab: 2);
      } else {
        _showSnack('Unlocks at ${accessory.requiredXp} XP!');
      }
      return;
    }
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    final next = pet.accessory == accessory ? null : accessory;
    try {
      await ref.read(couplePetProvider.notifier).equipAccessory(next);
    } catch (_) {
      _showSnack('Couldn’t update accessory right now.');
    }
  }

  Future<void> _openMinigame(CouplePet pet) async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    final result = await PetMinigameSheet.show(
      context,
      pet: pet,
      onSubmitScore: (score) =>
          ref.read(couplePetProvider.notifier).completeMinigame(score),
    );
    if (!mounted || result == null || !result.ok) return;
    _react(
      PetCareAction.play,
      result.isNewHighScore
          ? 'Woohoo! New high score of ${result.score}! 🎉🍑'
          : 'That was so fun! Scored ${result.score} together! 🍑✨',
    );
    if (result.evolved) {
      _showSnack(
        '✨ ${pet.name} evolved into a ${result.pet?.stage.label ?? 'new stage'}!',
      );
    }
  }

  Future<void> _claimDailyWish(CouplePet pet, PetDailyWish wish) async {
    if (_busy || _claimingWishes.contains(wish)) return;
    if (CouplePetMath.isWishClaimedToday(pet, wish)) return;
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    setState(() {
      _busy = true;
      _claimingWishes.add(wish);
    });
    try {
      final result = await ref
          .read(couplePetProvider.notifier)
          .claimDailyWish(wish);
      if (!mounted) return;
      if (!result.ok) {
        _showSnack('This daily wish was already claimed today 🌟');
        return;
      }
      _react(PetCareAction.cuddle, 'Wish came true! +1 Peach Treat 🌟🍑');
      if (result.evolved) {
        _showSnack(
          '✨ ${pet.name} evolved into a ${result.pet?.stage.label ?? 'new stage'}! (+${result.treatsAwarded} 🍑)',
        );
      } else {
        _showSnack(
          'Daily Wish claimed! +${result.treatsAwarded} 🍑 & +${result.xpGained} XP 🌟',
        );
      }
    } catch (_) {
      _showSnack('Couldn’t claim daily wish right now. Try again!');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _claimingWishes.remove(wish);
        });
      }
    }
  }

  Future<void> _openDecorShop(CouplePet pet, {int initialTab = 0}) async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _PetDecorShopSheet(
        initialTab: initialTab,
        onPurchaseOrEquip: (kind, itemId) async {
          final result = await ref
              .read(couplePetProvider.notifier)
              .purchaseOrEquipDecor(kind: kind, itemId: itemId);
          if (!mounted) return result;
          if (!result.ok && result.reason == 'insufficient_treats') {
            _showSnack(
              kind == 'accessory'
                  ? 'Need ${result.price} Peach Treats for that outfit 🍑'
                  : 'Need ${result.price} Peach Treats for that decor 🍑',
            );
          } else if (result.purchased) {
            _showSnack(
              kind == 'accessory'
                  ? 'Unlocked & equipped new outfit! ✨'
                  : 'Unlocked & decorated your cozy room! ✨',
            );
          }
          return result;
        },
      ),
    );
  }

  Future<void> _startAdventure(PetAdventureDestination destination) async {
    if (_busy) return;
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    setState(() {
      _busy = true;
      _justClaimedAdventure = false;
    });
    try {
      final result = await ref
          .read(couplePetProvider.notifier)
          .startAdventure(destination);
      if (!mounted) return;
      if (result.ok) {
        _showSnack(
          'Off to ${destination.label} ${destination.emoji}! Returning in 2 hours.',
        );
      } else {
        _showSnack('Your pet is already out on an adventure!');
      }
    } catch (_) {
      _showSnack('Couldn’t start adventure right now. Try again!');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _claimAdventure(CouplePet pet) async {
    if (_busy || _claimingAdventure) return;
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    setState(() {
      _busy = true;
      _claimingAdventure = true;
    });
    try {
      final result = await ref
          .read(couplePetProvider.notifier)
          .claimAdventure();
      if (!mounted) return;
      if (!result.ok) {
        if (result.reason == 'in_progress') {
          _showSnack(
            'Still exploring — returns in ${CouplePetMath.formatCooldown(result.remainingSeconds)}!',
          );
        } else {
          _showSnack('No finished adventure to claim yet.');
        }
        return;
      }
      setState(() => _justClaimedAdventure = true);
      await _showPostcardSheet(petName: pet.name, result: result);
    } catch (_) {
      _showSnack('Couldn’t claim postcard right now. Try again!');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _claimingAdventure = false;
        });
      }
    }
  }

  Future<void> _showPostcardSheet({
    required String petName,
    required PetAdventureClaimResult result,
  }) async {
    final sticker = result.stickerId != null
        ? PetCollectibleSticker.lookup(result.stickerId!)
        : null;
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) {
        final palette = context.dearlyPalette;
        final text = Theme.of(context).textTheme;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Adventure Postcard 📮',
                  style: text.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                CozyEntrance(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: palette.surfaceSoft,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: palette.primary, width: 1.4),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'AIR MAIL',
                                    style: text.labelSmall?.copyWith(
                                      letterSpacing: 2,
                                      color: palette.emphasis,
                                    ),
                                  ),
                                  Text(
                                    'From $petName',
                                    style: text.titleMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  for (int i = 0; i < 3; i++)
                                    Container(
                                      width: 94 - i * 12.0,
                                      height: 1,
                                      margin: const EdgeInsets.only(bottom: 3),
                                      color: palette.primary,
                                    ),
                                ],
                              ),
                            ),
                            Transform.rotate(
                              angle: .11,
                              child: CustomPaint(
                                foregroundPainter: _StampEdge(
                                  palette.primaryDeep,
                                ),
                                child: Container(
                                  width: 62,
                                  height: 70,
                                  color: palette.cardSurface,
                                  alignment: Alignment.center,
                                  child: Text(
                                    sticker?.emoji ?? '💌',
                                    style: const TextStyle(fontSize: 30),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          result.postcardNote ??
                              '$petName returned with sweet memories!',
                          style: text.bodyMedium?.copyWith(
                            color: palette.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        if (sticker != null) ...[
                          Transform.rotate(
                            angle: -.045,
                            child: DecoratedBox(
                              decoration: ShapeDecoration(
                                shape: StadiumBorder(
                                  side: BorderSide(
                                    color: palette.cardSurface,
                                    width: 3,
                                  ),
                                ),
                                color: palette.accentGlow,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                child: Text(
                                  '${sticker.emoji} ${sticker.title}',
                                  style: text.titleSmall,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            result.isNewSticker
                                ? 'NEW STICKER UNLOCKED ✨'
                                : 'KEEPSAKE POSTCARD 💕',
                            style: text.labelSmall?.copyWith(
                              color: palette.emphasis,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            _PetBadge(
                              label: '+${result.treatsAwarded} 🍑 Treats',
                              highlighted: true,
                            ),
                            _PetBadge(
                              label: '+${result.xpGained} XP',
                              icon: Icons.auto_awesome_rounded,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Collect & Save to Diary'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final petAsync = ref.watch(couplePetProvider);
    final diary =
        ref.watch(petDiaryProvider).asData?.value ?? const <PetDiaryEntry>[];
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final statuses =
        ref.watch(coupleStatusesProvider).asData?.value ??
        const <PartnerStatus>[];
    final loveNotes =
        ref.watch(loveNotesProvider).asData?.value ?? const <LoveNote>[];
    final messages =
        ref.watch(coupleMessagesProvider).asData?.value ??
        const <CoupleMessage>[];
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final pet = petAsync.asData?.value;
    final me = session?.profile;
    final partner = session?.partnerProfile;
    final myName = (me?.nickname?.isNotEmpty ?? false) ? me!.nickname! : 'You';
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'Your Partner';

    final now = DateTime.now();
    bool isToday(DateTime dt) {
      final local = dt.toLocal();
      return local.year == now.year &&
          local.month == now.month &&
          local.day == now.day;
    }

    final connectedToday =
        statuses.any((s) => isToday(s.updatedAt)) ||
        loveNotes.any((n) => isToday(n.createdAt)) ||
        messages.any((m) => isToday(m.createdAt)) ||
        CouplePetMath.isUtcDateToday(pet?.lastStreakDate, now: now);

    return Scaffold(
      appBar: AppBar(
        title: Text(pet?.name ?? 'Couple Pet'),
        actions: [
          if (pet != null) ...[
            IconButton(
              tooltip: 'Cozy Room Shop',
              onPressed: () => _openDecorShop(pet),
              icon: const Icon(Icons.storefront_rounded),
            ),
            IconButton(
              tooltip: 'Rename pet',
              onPressed: () => _renamePet(pet),
              icon: const Icon(Icons.edit_rounded),
            ),
          ],
        ],
      ),
      body: DearlyBackground(
        ambient: true,
        child: SafeArea(
          top: false,
          child: petAsync.isLoading && pet == null
              ? Center(
                  child: Text(
                    'Checking in on your pet…',
                    style: text.bodyMedium,
                  ),
                )
              : RefreshIndicator(
                  color: palette.primaryDeep,
                  backgroundColor: palette.cardSurface,
                  onRefresh: () => Future.wait([
                    ref.read(couplePetProvider.notifier).refresh(),
                    ref.read(petDiaryProvider.notifier).refresh(),
                  ]),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (pet == null)
                          _buildAdoptionView(context, palette, text)
                        else
                          ..._buildHabitatView(
                            context,
                            pet: pet,
                            diary: diary,
                            connectedToday: connectedToday,
                            myUserId: me?.id,
                            myName: myName,
                            partnerName: partnerName,
                            palette: palette,
                            text: text,
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildAdoptionView(
    BuildContext context,
    DearlyPalette palette,
    TextTheme text,
  ) {
    return CozyEntrance(
      child: PastelCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: CouplePetIllustration(
                species: _adoptSpecies,
                stage: PetStage.baby,
                size: 124,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Adopt Your Shared Pet',
              style: text.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Pick a companion to hatch together. Feed, cuddle, play, decorate their room, and send them on 2-hour adventures!',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 96 + MediaQuery.textScalerOf(context).scale(50),
              children: [
                for (final species in PetSpecies.values)
                  InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      ref
                          .read(devicePreferencesProvider.notifier)
                          .hapticSelection();
                      setState(() => _adoptSpecies = species);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _adoptSpecies == species
                            ? Color.alphaBlend(
                                palette.selectionGlow,
                                palette.surfaceSoft,
                              )
                            : palette.surfaceSoft.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: _adoptSpecies == species
                              ? palette.primaryDeep
                              : palette.cardBorder,
                          width: _adoptSpecies == species ? 1.8 : 1.1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CouplePetIllustration(
                            species: species,
                            stage: PetStage.baby,
                            size: 62,
                            animate: false,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            species.label,
                            style: text.titleSmall,
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            species.tagline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _nameController,
              maxLength: CouplePet.maxNameLength,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Pet Name',
                hintText: 'e.g. Mochi, Peachy, Boba…',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _adopt,
              icon: const Icon(Icons.favorite_rounded, size: 19),
              label: Text(_busy ? 'Adopting…' : 'Adopt Together'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildHabitatView(
    BuildContext context, {
    required CouplePet pet,
    required List<PetDiaryEntry> diary,
    required bool connectedToday,
    required String? myUserId,
    required String myName,
    required String partnerName,
    required DearlyPalette palette,
    required TextTheme text,
  }) {
    final stats = CouplePetMath.effectiveStats(pet);
    final mood = CouplePetMath.moodLabel(stats);
    final progress = CouplePetMath.stageProgress(pet.xp);
    final nextXp = pet.stage.nextStageXp;
    final minigameCooldown = CouplePetMath.remainingMinigameCooldownSeconds(
      pet,
    );
    final lastCare = CouplePetMath.formatLastCareNote(
      pet,
      myUserId: myUserId,
      myName: myName,
      partnerName: partnerName,
    );
    final backdrop = pet.roomBackdrop;
    final placedProps = {
      for (final propId in pet.roomProps) ?PetRoomProp.tryFromDbValue(propId),
    };

    return [
      // 1. Cozy Room Stage + Interactive Tap-to-Pet
      CozyEntrance(
        child: PastelCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 6,
                children: [
                  _PetBadge(
                    label: pet.stage.label,
                    icon: Icons.auto_awesome_rounded,
                  ),
                  if (pet.careStreak > 0)
                    _PetBadge(label: '🔥 ${pet.careStreak}d streak'),
                  _PetBadge(
                    label: '🍑 ${pet.treats} Treats',
                    highlighted: true,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Interactive Cozy Room Canvas
              GestureDetector(
                onTap: () => _handleTapToPet(
                  pet,
                  myUserId: myUserId,
                  partnerName: partnerName,
                ),
                behavior: HitTestBehavior.opaque,
                child: Semantics(
                  button: true,
                  label: backdrop.label,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CozyRoom(
                        backdrop: backdrop,
                        props: placedProps,
                        child: CouplePetIllustration(
                          species: pet.species,
                          stage: pet.stage,
                          accessory: pet.accessory,
                          sleepy: stats.isSleepy,
                          size: 136,
                          reaction: _reaction,
                        ),
                      ),
                      const SizedBox(height: 8),
                      RepaintBoundary(
                        child: AnimatedSwitcher(
                          key: ValueKey(context.reduceMotion),
                          duration: context.switchDuration,
                          child: Semantics(
                            liveRegion: true,
                            key: ValueKey(_speechBubble),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: palette.surfaceSoft,
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(22),
                                ).copyWith(topLeft: const Radius.circular(6)),
                                border: Border.all(
                                  color: _speechBubble == null
                                      ? palette.cardBorder
                                      : palette.primary,
                                ),
                              ),
                              child: Text(
                                _speechBubble ?? 'Tap ${pet.name} to say hi 💕',
                                textAlign: TextAlign.center,
                                style: text.labelLarge?.copyWith(
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                pet.name,
                style: text.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                mood,
                style: text.titleSmall?.copyWith(color: palette.emphasis),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                lastCare,
                style: text.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 36 + MediaQuery.textScalerOf(context).scale(50),
                children: [
                  for (final action in PetCareAction.values)
                    _CareActionButton(
                      action: action,
                      cooldownSeconds: CouplePetMath.remainingCooldownSeconds(
                        pet,
                        action,
                      ),
                      disabled:
                          _busy ||
                          (action == PetCareAction.feed && pet.treats < 1),
                      onTap: () => _care(pet, action),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('pet-open-minigame-btn'),
                onPressed: _busy ? null : () => _openMinigame(pet),
                icon: minigameCooldown > 0
                    ? const Icon(Icons.schedule_rounded, size: 19)
                    : const DearlyIcon(DearlyGlyph.play, size: 22),
                label: Text(
                  minigameCooldown > 0
                      ? 'Catch the Peach · ${CouplePetMath.formatCooldown(minigameCooldown)}'
                      : 'Play Catch the Peach 🍑',
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _openDecorShop(pet),
                icon: const Icon(Icons.storefront_rounded, size: 18),
                label: const Text('Cozy Room & Outfit Shop'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),

      // 1.5 Daily Pet Wishes Card
      CozyEntrance(
        delayMs: 35,
        child: _PetDailyWishesCard(
          key: const ValueKey('pet-daily-wishes-card'),
          pet: pet,
          connectedToday: connectedToday,
          busy: _busy,
          claimingWishes: _claimingWishes,
          onClaim: (wish) => _claimDailyWish(pet, wish),
        ),
      ),
      const SizedBox(height: 16),

      // 2. 2-Hour Adventures Card
      CozyEntrance(
        delayMs: 50,
        child: _PetAdventureCard(
          pet: pet,
          busy: _busy,
          claiming: _claimingAdventure,
          justClaimed: _justClaimedAdventure,
          onStart: _startAdventure,
          onClaim: () => _claimAdventure(pet),
        ),
      ),
      const SizedBox(height: 16),

      // 3. Stats & Growth XP
      CozyEntrance(
        delayMs: 90,
        child: PastelCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Care Together', style: text.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Earn Peach Treats from Daily Questions, Love Notes, Monthsary tasks, and 2-Hour Adventures.',
                style: text.bodySmall,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Growth XP', style: text.labelLarge),
                  Text(
                    nextXp == null
                        ? '${pet.xp} XP · Max Stage!'
                        : '${pet.xp} / $nextXp XP',
                    style: text.bodySmall?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              CozyProgressBar(
                value: progress,
                minHeight: 10,
                backgroundColor: palette.surfaceSoft,
                color: palette.primaryDeep,
              ),
              const SizedBox(height: 18),
              _StatBar(
                label: 'Fullness',
                glyph: DearlyGlyph.peach,
                value: stats.fullness,
              ),
              const SizedBox(height: 10),
              _StatBar(
                label: 'Happiness',
                glyph: DearlyGlyph.heart,
                value: stats.happiness,
              ),
              const SizedBox(height: 10),
              _StatBar(
                label: 'Rest',
                glyph: DearlyGlyph.moon,
                value: stats.rest,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),

      // 4. Cozy Wardrobe
      CozyEntrance(
        delayMs: 120,
        child: PastelCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Cozy Wardrobe', style: text.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          'Unlock classics with XP or shop new outfits with Peach Treats!',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _openDecorShop(pet, initialTab: 2),
                    child: const Text('Shop'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in PetAccessory.values)
                    _AccessoryChip(
                      species: pet.species,
                      accessory: item,
                      unlocked: pet.ownsAccessory(item),
                      equipped: pet.accessory == item,
                      onTap: () => _toggleAccessory(pet, item),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),

      // 4.5 Milestone Badges
      CozyEntrance(
        delayMs: 135,
        child: _PetMilestoneBadgesCard(
          key: const ValueKey('pet-milestone-badges-card'),
          pet: pet,
        ),
      ),
      const SizedBox(height: 16),

      // 5. Care Diary, Care Streak & Sticker Album
      CozyEntrance(
        delayMs: 150,
        child: PastelCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Care Diary & Keepsakes', style: text.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          '${pet.collectedStickers.length}/${PetCollectibleSticker.catalog.length} adventure stickers collected',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  _PetBadge(
                    label: '🔥 ${pet.careStreak}d Streak',
                    highlighted: pet.careStreak > 0,
                  ),
                ],
              ),
              if (pet.collectedStickers.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in pet.collectedStickers)
                      Builder(
                        builder: (context) {
                          final sticker = PetCollectibleSticker.lookup(id);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: palette.cardBorder),
                            ),
                            child: Text(
                              '${sticker.emoji} ${sticker.title}',
                              style: text.labelSmall?.copyWith(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              if (diary.isEmpty)
                Text(
                  'Care actions, decor unlocks, and adventure postcards will be recorded here together 🐾',
                  style: text.bodySmall,
                )
              else
                for (var i = 0; i < diary.take(8).length; i++) ...[
                  if (i > 0) Divider(height: 16, color: palette.cardBorder),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        diary[i].emoji,
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              diary[i].summary,
                              style: text.bodyMedium?.copyWith(
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatRelativeTime(diary[i].createdAt),
                              style: text.bodySmall?.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
            ],
          ),
        ),
      ),
    ];
  }
}

class _PetAdventureCard extends StatelessWidget {
  const _PetAdventureCard({
    required this.pet,
    required this.busy,
    required this.claiming,
    required this.justClaimed,
    required this.onStart,
    required this.onClaim,
  });

  final CouplePet pet;
  final bool busy;
  final bool claiming;
  final bool justClaimed;
  final ValueChanged<PetAdventureDestination> onStart;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final isActive = pet.isOnAdventure;
    final ready = pet.isAdventureReady();
    final remaining = pet.adventureRemaining();

    return PastelCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('2-Hour Adventures', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Send ${pet.name} out to bring back +2 🍑 & collectible stickers!',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!isActive && justClaimed)
                Container(
                  key: const ValueKey('pet-adventure-claimed-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Text(
                    'Claimed ✓',
                    style: text.labelSmall?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                const Text('🎒', style: TextStyle(fontSize: 24)),
            ],
          ),
          const SizedBox(height: 14),
          if (isActive) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surfaceSoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: ready ? palette.primaryDeep : palette.cardBorder,
                  width: ready ? 1.5 : 1.1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        pet.adventureDestination!.emoji,
                        style: const TextStyle(fontSize: 24),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pet.adventureDestination!.label,
                              style: text.titleMedium,
                            ),
                            Text(
                              ready
                                  ? '${pet.name} is back with a postcard!'
                                  : CouplePetMath.formatAdventureRemaining(
                                      remaining,
                                    ),
                              style: text.labelMedium?.copyWith(
                                color: palette.emphasis,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CozyProgressBar(
                    value: ready
                        ? 1.0
                        : (1.0 -
                                  (remaining.inSeconds /
                                      PetAdventureDestination
                                          .adventureDuration
                                          .inSeconds))
                              .clamp(0.05, 1.0),
                    minHeight: 8,
                    backgroundColor: palette.cardSurface,
                    color: palette.primaryDeep,
                  ),
                  if (ready) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const ValueKey('pet-adventure-claim-btn'),
                      onPressed: (busy || claiming) ? null : onClaim,
                      icon: const Icon(Icons.mail_rounded, size: 18),
                      label: Text(
                        claiming ? 'Claiming…' : 'Claim Postcard & +2 🍑',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final dest in PetAdventureDestination.values)
                  ActionChip(
                    avatar: Text(
                      dest.emoji,
                      style: const TextStyle(fontSize: 15),
                    ),
                    label: Text(dest.label),
                    backgroundColor: palette.surfaceSoft,
                    side: BorderSide(color: palette.cardBorder),
                    shape: const StadiumBorder(),
                    onPressed: busy ? null : () => onStart(dest),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PetDecorShopSheet extends ConsumerStatefulWidget {
  const _PetDecorShopSheet({
    required this.onPurchaseOrEquip,
    this.initialTab = 0,
  });

  final Future<PetDecorResult> Function(String kind, String itemId)
  onPurchaseOrEquip;
  final int initialTab;

  @override
  ConsumerState<_PetDecorShopSheet> createState() => _PetDecorShopSheetState();
}

class _PetDecorShopSheetState extends ConsumerState<_PetDecorShopSheet> {
  late int _tab; // 0 = Backdrops, 1 = Cozy Props, 2 = Outfits
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 2);
  }

  Future<void> _tapItem(String kind, String itemId) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPurchaseOrEquip(kind, itemId);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pet = ref.watch(couplePetProvider).asData?.value;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    if (pet == null) return const SizedBox.shrink();

    final shopOutfits = PetAccessory.values
        .where((a) => a.isShopOutfit)
        .toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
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
                    child: Text(
                      'Cozy Room & Outfit Shop',
                      style: text.titleLarge,
                    ),
                  ),
                  _PetBadge(label: '🍑 ${pet.treats}', highlighted: true),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: const Center(child: Text('Backdrops')),
                      selected: _tab == 0,
                      onSelected: (_) => setState(() => _tab = 0),
                      shape: const StadiumBorder(),
                      selectedColor: palette.surfaceSoft,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ChoiceChip(
                      showCheckmark: false,
                      label: const Center(child: Text('Props')),
                      selected: _tab == 1,
                      onSelected: (_) => setState(() => _tab = 1),
                      shape: const StadiumBorder(),
                      selectedColor: palette.surfaceSoft,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ChoiceChip(
                      key: const ValueKey('pet-shop-outfits-tab'),
                      showCheckmark: false,
                      label: const Center(child: Text('Outfits')),
                      selected: _tab == 2,
                      onSelected: (_) => setState(() => _tab = 2),
                      shape: const StadiumBorder(),
                      selectedColor: palette.surfaceSoft,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (_tab == 0)
                      for (final bg in PetRoomBackdrop.values) ...[
                        _DecorShopTile(
                          emoji: bg.emoji,
                          title: bg.label,
                          owned: pet.ownsBackdrop(bg),
                          equipped: pet.roomBackdrop == bg,
                          price: bg.priceTreats,
                          busy: _busy,
                          backdrop: bg,
                          onTap: () => _tapItem('backdrop', bg.dbValue),
                        ),
                        const SizedBox(height: 10),
                      ]
                    else if (_tab == 1)
                      for (final prop in PetRoomProp.values) ...[
                        _DecorShopTile(
                          emoji: prop.emoji,
                          title: switch (prop) {
                            PetRoomProp.moonLamp => 'Moon Lamp & Cat Tree',
                            PetRoomProp.plushCushion =>
                              'Bear Plushie & Cushion',
                            _ => prop.label,
                          },
                          owned: pet.ownsProp(prop),
                          equipped: pet.hasPropPlaced(prop),
                          price: prop.priceTreats,
                          busy: _busy,
                          onTap: () => _tapItem('prop', prop.dbValue),
                        ),
                        const SizedBox(height: 10),
                      ]
                    else
                      for (final outfit in shopOutfits) ...[
                        _DecorShopTile(
                          emoji: outfit.emoji,
                          preview: CouplePetIllustration(
                            species: pet.species,
                            stage: pet.stage,
                            accessory: outfit,
                            size: 52,
                            animate: false,
                          ),
                          title: outfit.label,
                          subtitle: 'Wearable Pet 3.0 outfit',
                          owned: pet.ownsAccessory(outfit),
                          equipped: pet.accessory == outfit,
                          price: outfit.priceTreats,
                          busy: _busy,
                          ownedActionLabel: 'Wear',
                          equippedActionLabel: 'Take Off',
                          onTap: () => _tapItem('accessory', outfit.dbValue),
                        ),
                        const SizedBox(height: 10),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DecorShopTile extends StatelessWidget {
  const _DecorShopTile({
    this.preview,
    required this.emoji,
    required this.title,
    this.subtitle,
    required this.owned,
    required this.equipped,
    required this.price,
    required this.busy,
    this.backdrop,
    this.ownedActionLabel,
    this.equippedActionLabel,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final String? subtitle;
  final bool owned;
  final bool equipped;
  final int price;
  final bool busy;
  final Widget? preview;
  final PetRoomBackdrop? backdrop;
  final String? ownedActionLabel;
  final String? equippedActionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final actionLabel = equipped
        ? equippedActionLabel ?? (backdrop == null ? 'Remove' : 'Equipped')
        : owned
        ? ownedActionLabel ?? 'Place'
        : 'Unlock · $price 🍑';

    return Material(
      color: equipped ? palette.surfaceSoft : palette.background,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: equipped ? palette.primaryDeep : palette.cardBorder,
              width: equipped ? 1.6 : 1.1,
            ),
          ),
          child: Row(
            children: [
              if (backdrop case final room?)
                RoomPreview(backdrop: room)
              else if (preview != null)
                preview!
              else
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.cardSurface,
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Text(emoji, style: const TextStyle(fontSize: 20)),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    if (backdrop case final room?)
                      Text(switch (room) {
                        PetRoomBackdrop.sunnyWindow => 'Morning sunshine',
                        PetRoomBackdrop.starryLoft => 'Starry attic',
                        PetRoomBackdrop.sakuraCafe => 'Sakura balcony',
                        PetRoomBackdrop.peachMeadow => 'Matcha cafe',
                        PetRoomBackdrop.cozyLibrary => 'Reading nook',
                      }, style: text.bodySmall)
                    else if (subtitle != null)
                      Text(subtitle!, style: text.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: equipped ? palette.primary : palette.cardSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  actionLabel,
                  style: text.labelSmall?.copyWith(
                    color: equipped ? palette.onPrimary : palette.emphasis,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PetBadge extends StatelessWidget {
  const _PetBadge({required this.label, this.icon, this.highlighted = false});

  final String label;
  final IconData? icon;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: highlighted
            ? Color.lerp(palette.surfaceSoft, palette.accentGlow, 0.55)
            : palette.surfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: palette.emphasis),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: palette.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.glyph,
    required this.value,
  });

  final String label;
  final DearlyGlyph glyph;
  final int value;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            DearlyIcon(glyph, size: 19),
            const SizedBox(width: 7),
            Text(label, style: text.labelLarge),
            const Spacer(),
            Text(
              '$value%',
              style: text.labelMedium?.copyWith(
                color: palette.emphasis,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        CozyProgressBar(
          value: (value / 100).clamp(0.0, 1.0),
          minHeight: 8,
          backgroundColor: palette.surfaceSoft,
          color: value <= 35 ? palette.primaryDeep : palette.primary,
        ),
      ],
    );
  }
}

class _CareActionButton extends StatelessWidget {
  const _CareActionButton({
    required this.action,
    required this.cooldownSeconds,
    required this.disabled,
    required this.onTap,
  });

  final PetCareAction action;
  final int cooldownSeconds;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final onCooldown = cooldownSeconds > 0;
    final subtitle = onCooldown
        ? CouplePetMath.formatCooldown(cooldownSeconds)
        : action.costTreats > 0
        ? '-${action.costTreats} 🍑 · +${action.xpGain} XP'
        : '+${action.xpGain} XP';

    return CozyPressScale(
      enabled: !disabled && !onCooldown,
      child: Opacity(
        opacity: onCooldown || disabled ? 0.65 : 1,
        child: Material(
          color: onCooldown
              ? palette.surfaceSoft.withValues(alpha: 0.5)
              : palette.surfaceSoft,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: onCooldown ? palette.cardBorder : palette.primary,
                  width: 1.2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      DearlyIcon(
                        switch (action) {
                          PetCareAction.feed => DearlyGlyph.peach,
                          PetCareAction.cuddle => DearlyGlyph.heart,
                          PetCareAction.play => DearlyGlyph.play,
                          PetCareAction.tuckIn => DearlyGlyph.moon,
                        },
                        size: 21,
                        active: !onCooldown,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(action.label, style: text.titleSmall),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: text.labelSmall?.copyWith(
                      color: onCooldown
                          ? palette.textSecondary
                          : palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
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

class _AccessoryChip extends StatelessWidget {
  final PetSpecies species;
  const _AccessoryChip({
    required this.species,
    required this.accessory,
    required this.unlocked,
    required this.equipped,
    required this.onTap,
  });

  final PetAccessory accessory;
  final bool unlocked;
  final bool equipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Opacity(
      opacity: unlocked ? 1 : 0.55,
      child: Material(
        color: equipped
            ? Color.alphaBlend(palette.selectionGlow, palette.surfaceSoft)
            : palette.surfaceSoft,
        shape: StadiumBorder(
          side: BorderSide(
            color: equipped ? palette.primaryDeep : palette.cardBorder,
            width: equipped ? 1.6 : 1.1,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (unlocked)
                  CouplePetIllustration(
                    species: species,
                    stage: PetStage.companion,
                    accessory: accessory,
                    size: 32,
                    animate: false,
                  )
                else
                  const DearlyIcon(DearlyGlyph.lock, size: 20, active: false),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    unlocked
                        ? accessory.label
                        : accessory.isShopOutfit
                        ? '${accessory.label} (${accessory.priceTreats} 🍑)'
                        : '${accessory.label} (${accessory.requiredXp} XP)',
                    style: text.labelLarge?.copyWith(
                      fontSize: 13.5,
                      color: equipped ? palette.emphasis : palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PetDailyWishesCard extends StatelessWidget {
  const _PetDailyWishesCard({
    super.key,
    required this.pet,
    required this.connectedToday,
    required this.busy,
    required this.claimingWishes,
    required this.onClaim,
  });

  final CouplePet pet;
  final bool connectedToday;
  final bool busy;
  final Set<PetDailyWish> claimingWishes;
  final ValueChanged<PetDailyWish> onClaim;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final claimedCount = CouplePetMath.dailyWishesClaimedCount(pet);
    final cuddleDone = CouplePetMath.isPetCuddleWishComplete(pet);

    return PastelCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Daily Pet Wishes', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Each wish earns 1 Peach Treat and 5 XP.',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              _PetBadge(
                label: '$claimedCount/2',
                highlighted: claimedCount == 2,
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < PetDailyWish.values.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final wish = PetDailyWish.values[i];
                final claimed = CouplePetMath.isWishClaimedToday(pet, wish);
                final claiming = claimingWishes.contains(wish);
                final ready = switch (wish) {
                  PetDailyWish.petCuddle => cuddleDone,
                  PetDailyWish.dailyConnect => connectedToday,
                };

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: claimed
                        ? palette.surfaceSoft.withValues(alpha: 0.6)
                        : palette.surfaceSoft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: ready && !claimed
                          ? palette.primaryDeep
                          : palette.cardBorder,
                      width: ready && !claimed ? 1.5 : 1.1,
                    ),
                  ),
                  child: Row(
                    children: [
                      DearlyIconBadge(
                        key: ValueKey('pet-wish-check-${wish.dbValue}'),
                        size: 36,
                        child: claimed
                            ? const Icon(Icons.check_rounded)
                            : DearlyIcon(
                                wish == PetDailyWish.petCuddle
                                    ? DearlyGlyph.paw
                                    : DearlyGlyph.letter,
                                size: 21,
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              wish.title,
                              style: text.titleSmall?.copyWith(
                                decoration: claimed
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              claimed
                                  ? 'Claimed today'
                                  : ready
                                  ? 'Ready to claim!'
                                  : wish.subtitle,
                              style: text.bodySmall?.copyWith(
                                fontSize: 12,
                                color: ready && !claimed
                                    ? palette.emphasis
                                    : palette.textSecondary,
                                fontWeight: ready && !claimed
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      CozyCelebration(
                        complete: claimed,
                        child: RepaintBoundary(
                          child: AnimatedSwitcher(
                            key: ValueKey(context.reduceMotion),
                            duration: context.switchDuration,
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: animation
                                        .drive(
                                          CurveTween(
                                            curve: const DearlySpring(),
                                          ),
                                        )
                                        .drive(Tween(begin: .84, end: 1.0)),
                                    child: child,
                                  ),
                                ),
                            child: claimed
                                ? Semantics(
                                    button: false,
                                    enabled: false,
                                    label: 'Claimed',
                                    child: Container(
                                      key: ValueKey(
                                        'pet-wish-claimed-${wish.dbValue}',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.cardSurface,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: palette.cardBorder,
                                        ),
                                      ),
                                      child: Text(
                                        'Claimed ✓',
                                        style: text.labelSmall?.copyWith(
                                          color: palette.textPrimary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  )
                                : CozyPressScale(
                                    enabled: ready && !busy && !claiming,
                                    child: FilledButton.icon(
                                      key: ValueKey(
                                        'pet-wish-claim-${wish.dbValue}',
                                      ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: ready
                                            ? palette.primary
                                            : palette.cardSurface,
                                        foregroundColor: ready
                                            ? palette.onPrimary
                                            : palette.emphasis,
                                        minimumSize: const Size(0, 48),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 12,
                                        ),
                                      ),
                                      onPressed: (busy || claiming)
                                          ? null
                                          : () => onClaim(wish),
                                      icon: const DearlyIcon(
                                        DearlyGlyph.peach,
                                        size: 17,
                                      ),
                                      label: Text(
                                        claiming ? 'Claiming…' : 'Claim',
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _PetMilestoneBadgesCard extends StatelessWidget {
  const _PetMilestoneBadgesCard({super.key, required this.pet});

  final CouplePet pet;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final unlockedCount = PetMilestoneBadge.values
        .where((b) => pet.hasBadge(b))
        .length;

    return PastelCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Milestone Badges', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Collect cozy keepsake badges as you care & play together.',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              _PetBadge(
                label: '$unlockedCount/${PetMilestoneBadge.values.length}',
                highlighted: unlockedCount > 0,
              ),
            ],
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 65 + MediaQuery.textScalerOf(context).scale(76),
            children: [
              for (final badge in PetMilestoneBadge.values)
                Builder(
                  builder: (context) {
                    final unlocked = pet.hasBadge(badge);
                    final hint = CouplePetMath.badgeProgressHint(pet, badge);
                    return Semantics(
                      label: unlocked ? "Unlocked" : "Locked",
                      child: Container(
                        key: ValueKey('pet-badge-${badge.dbValue}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: unlocked
                              ? Color.lerp(
                                  palette.surfaceSoft,
                                  palette.accentGlow,
                                  0.38,
                                )
                              : palette.surfaceSoft.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: unlocked
                                ? palette.primaryDeep
                                : palette.cardBorder,
                            width: unlocked ? 1.5 : 1.1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            DearlyIconBadge(
                              child: DearlyIcon(
                                unlocked
                                    ? switch (badge) {
                                        PetMilestoneBadge.firstFriend =>
                                          DearlyGlyph.paw,
                                        PetMilestoneBadge.streak7 =>
                                          DearlyGlyph.medal,
                                        PetMilestoneBadge.explorer5 =>
                                          DearlyGlyph.decide,
                                        PetMilestoneBadge.gamer20 =>
                                          DearlyGlyph.peach,
                                      }
                                    : DearlyGlyph.lock,
                                active: unlocked,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              badge.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: text.titleSmall?.copyWith(
                                color: unlocked
                                    ? palette.emphasis
                                    : palette.textPrimary,
                              ),
                            ),
                            Text(
                              hint,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: text.labelSmall?.copyWith(
                                fontSize: 11,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StampEdge extends CustomPainter {
  const _StampEdge(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawRect((Offset.zero & size).deflate(6), pen);
    for (double x = 3; x < size.width; x += 7) {
      for (final y in [3.0, size.height - 3]) {
        canvas.drawCircle(Offset(x, y), 1, pen);
      }
    }
    for (double y = 10; y < size.height - 6; y += 7) {
      for (final x in [3.0, size.width - 3]) {
        canvas.drawCircle(Offset(x, y), 1, pen);
      }
    }
  }

  @override
  bool shouldRepaint(_StampEdge old) => old.color != color;
}
