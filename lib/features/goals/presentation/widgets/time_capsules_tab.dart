import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/storage/dearly_media_service.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/photo_preview.dart';
import '../../../home/domain/dashboard_models.dart' show formatShortDate;
import '../../../onboarding/presentation/couple_state_provider.dart';
import '../../domain/goals_models.dart';
import '../goals_providers.dart';
import 'wax_letter.dart';

class TimeCapsulesTab extends ConsumerStatefulWidget {
  const TimeCapsulesTab({super.key});

  @override
  ConsumerState<TimeCapsulesTab> createState() => _TimeCapsulesTabState();
}

class _TimeCapsulesTabState extends ConsumerState<TimeCapsulesTab> {
  Timer? _countdownTicker;
  String? _openingId;

  @override
  void initState() {
    super.initState();
    _countdownTicker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openComposer() async {
    final draft =
        await showModalBottomSheet<
          ({
            String title,
            String occasionLabel,
            String messageBody,
            DateTime unlockAt,
            XFile? photoFile,
          })
        >(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          showDragHandle: true,
          sheetAnimationStyle: context.sheetMotion,
          builder: (_) => _CapsuleComposerSheet(
            media: ref.read(dearlyMediaServiceProvider),
          ),
        );
    if (draft == null || !mounted) return;
    context.impactFeedback(strong: true);
    try {
      await ref
          .read(timeCapsulesProvider.notifier)
          .createCapsule(
            title: draft.title,
            occasionLabel: draft.occasionLabel,
            messageBody: draft.messageBody,
            unlockAt: draft.unlockAt,
            photoFile: draft.photoFile,
          );
      _showSnack(
        'Time Capsule sealed until ${formatShortDate(draft.unlockAt.toLocal())} 💌',
      );
    } catch (e) {
      _showSnack(
        e is StateError
            ? e.message
            : 'Couldn’t seal that capsule right now. Try again.',
      );
    }
  }

  Future<void> _unsealAndRead(
    TimeCapsule capsule, {
    required String authorName,
  }) async {
    if (_openingId != null) return;
    context.impactFeedback(strong: true);
    setState(() => _openingId = capsule.id);
    try {
      final opened = await ref
          .read(timeCapsulesProvider.notifier)
          .openCapsule(capsule.id);
      if (!mounted) return;
      await _showReaderSheet(opened, authorName: authorName, reveal: true);
    } catch (_) {
      _showSnack('Couldn’t unseal that capsule right now. Try again.');
    } finally {
      if (mounted) setState(() => _openingId = null);
    }
  }

  Future<void> _showReaderSheet(
    TimeCapsule capsule, {
    required String authorName,
    bool reveal = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: context.sheetMotion,
      builder: (_) => _CapsuleReaderSheet(
        reveal: reveal,
        capsule: capsule,
        authorName: authorName,
      ),
    );
  }

  Future<void> _confirmDelete(TimeCapsule capsule) async {
    final confirm = await showDearlyDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this Time Capsule?'),
        content: Text('“${capsule.title}” will be permanently removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await ref.read(timeCapsulesProvider.notifier).deleteCapsule(capsule);
      _showSnack('Time Capsule removed.');
    } catch (_) {
      _showSnack('Couldn’t delete that capsule right now.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final capsulesAsync = ref.watch(timeCapsulesProvider);
    final rawCapsules = capsulesAsync.asData?.value ?? const <TimeCapsule>[];
    final myUserId = ref.watch(goalsCurrentUserIdProvider);
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final myName = (session?.profile?.nickname?.isNotEmpty ?? false)
        ? session!.profile!.nickname!
        : 'You';
    final partnerName = (session?.partnerProfile?.nickname?.isNotEmpty ?? false)
        ? session!.partnerProfile!.nickname!
        : 'Your Partner';

    final now = DateTime.now().toUtc();
    // Apply viewer-side masking defense-in-depth on top of server RPC masking.
    final capsules = [
      for (final c in rawCapsules)
        TimeCapsuleLogic.maskForViewer(c, viewerUserId: myUserId, now: now),
    ];

    final readyCount = capsules
        .where((c) => c.isReadyToUnsealAt(now: now))
        .length;
    final sealedCount = capsules.where((c) => c.isLockedAt(now: now)).length;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CozyEntrance(
          child: PastelCard(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.cardBorder),
                  ),
                  alignment: Alignment.center,
                  child: const Text('💌', style: TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Open-When Capsules', style: text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        readyCount > 0
                            ? '$readyCount ready to unseal ✨ · $sealedCount sealed'
                            : sealedCount > 0
                            ? '$sealedCount sealed for future days'
                            : 'Write letters for future you 💕',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () {
                    context.impactFeedback();
                    _openComposer();
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.mail_lock_rounded, size: 18),
                  label: const Text('Seal'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (capsulesAsync.isLoading && capsules.isEmpty)
          PastelCard(
            child: Column(
              children: [
                CircularProgressIndicator(color: palette.primary),
                const SizedBox(height: 12),
                Text(
                  'Checking your sealed envelopes…',
                  style: text.titleMedium,
                ),
              ],
            ),
          )
        else if (capsulesAsync.hasError && capsules.isEmpty)
          PastelCard(
            child: Column(
              children: [
                Text('Couldn’t load Time Capsules', style: text.titleMedium),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(timeCapsulesProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try again'),
                ),
              ],
            ),
          )
        else if (capsules.isEmpty)
          PastelCard(
            child: Column(
              children: [
                const Text('⏳', style: TextStyle(fontSize: 38)),
                const SizedBox(height: 10),
                Text(
                  'No Time Capsules yet',
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Seal a love letter & photo for a future monthsary, anniversary, or rainy day. It stays locked until unlock time.',
                  style: text.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _openComposer,
                  icon: const Icon(Icons.edit_note_rounded, size: 20),
                  label: const Text('Write First Capsule'),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < capsules.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            CozyEntrance(
              key: ValueKey(capsules[i].id),
              delayMs: 38 + i * 28,
              child: _TimeCapsuleEnvelopeCard(
                capsule: capsules[i],
                now: now,
                isAuthoredByMe: capsules[i].isAuthoredBy(myUserId),
                authorName: capsules[i].isAuthoredBy(myUserId)
                    ? myName
                    : partnerName,
                isOpening: _openingId == capsules[i].id,
                onUnseal: () => _unsealAndRead(
                  capsules[i],
                  authorName: capsules[i].isAuthoredBy(myUserId)
                      ? myName
                      : partnerName,
                ),
                onRead: () => _showReaderSheet(
                  capsules[i],
                  authorName: capsules[i].isAuthoredBy(myUserId)
                      ? myName
                      : partnerName,
                ),
                onDelete: capsules[i].isAuthoredBy(myUserId)
                    ? () => _confirmDelete(capsules[i])
                    : null,
              ),
            ),
          ],
      ],
    );
  }
}

class _TimeCapsuleEnvelopeCard extends StatelessWidget {
  const _TimeCapsuleEnvelopeCard({
    required this.capsule,
    required this.now,
    required this.isAuthoredByMe,
    required this.authorName,
    required this.isOpening,
    required this.onUnseal,
    required this.onRead,
    this.onDelete,
  });

  final TimeCapsule capsule;
  final DateTime now;
  final bool isAuthoredByMe;
  final String authorName;
  final bool isOpening;
  final VoidCallback onUnseal;
  final VoidCallback onRead;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final isLocked = capsule.isLockedAt(now: now);
    final isReady = capsule.isReadyToUnsealAt(now: now);
    final countdown = TimeCapsuleLogic.formatCountdown(
      capsule.unlockAt,
      now: now,
    );

    return PastelCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WaxLetter(open: capsule.isOpened),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.surfaceSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: palette.cardBorder),
                          ),
                          child: Text(
                            capsule.occasionLabel,
                            style: text.labelSmall?.copyWith(
                              color: palette.emphasis,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isReady
                                ? palette.selectionGlow
                                : palette.background,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: palette.cardBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isLocked
                                    ? Icons.lock_clock_rounded
                                    : Icons.mark_email_read_rounded,
                                size: 14,
                                color: palette.emphasis,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  capsule.isOpened ? 'Opened ✨' : countdown,
                                  style: text.labelSmall?.copyWith(
                                    color: palette.emphasis,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(capsule.title, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'From $authorName · Unlocks ${formatShortDate(capsule.unlockAt.toLocal())}${capsule.hasPhoto ? ' · 📸' : ''}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'Delete capsule',
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: palette.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (isLocked) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surfaceSoft.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.cardBorder),
              ),
              child: isAuthoredByMe && capsule.authorLockedSummary != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your sealed note preview (hidden from your partner):',
                          style: text.labelSmall?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '“${capsule.authorLockedSummary!}”',
                          style: text.bodySmall?.copyWith(
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Icon(
                          Icons.lock_clock_rounded,
                          size: 18,
                          color: palette.emphasis,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Wax-sealed until ${formatShortDate(capsule.unlockAt.toLocal())}. Contents stay hidden until unlock time.',
                            style: text.bodySmall,
                          ),
                        ),
                      ],
                    ),
            ),
          ] else if (isReady) ...[
            FilledButton.icon(
              onPressed: isOpening ? null : onUnseal,
              icon: Icon(
                isOpening
                    ? Icons.hourglass_top_rounded
                    : Icons.auto_awesome_rounded,
                size: 19,
              ),
              label: Text(isOpening ? 'Unsealing…' : 'Break Wax Seal ✨'),
            ),
          ] else ...[
            if (capsule.messageBody != null)
              Text(
                capsule.messageBody!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(color: palette.textPrimary),
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRead,
              icon: const Icon(Icons.mark_email_read_outlined, size: 18),
              label: const Text('Read Full Letter'),
            ),
          ],
        ],
      ),
    );
  }
}

class _CapsuleReaderSheet extends ConsumerWidget {
  final bool reveal;
  const _CapsuleReaderSheet({
    required this.reveal,
    required this.capsule,
    required this.authorName,
  });

  final TimeCapsule capsule;
  final String authorName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final photoAsync = capsule.photoPath != null
        ? ref.watch(signedMediaUrlProvider(capsule.photoPath))
        : const AsyncData<String?>(null);
    final photoUrl = photoAsync.asData?.value;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: WaxLetter(open: true, reveal: reveal)),
              const SizedBox(height: 10),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Text(
                    '💌 ${capsule.occasionLabel}',
                    style: text.labelMedium?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                capsule.title,
                textAlign: TextAlign.center,
                style: text.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Written by $authorName · Sealed ${formatShortDate(capsule.createdAt.toLocal())}',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
              const SizedBox(height: 18),
              if (photoUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    height: 220,
                    width: double.infinity,
                    child: PhotoPreview(
                      tag: 'capsule-photo-${capsule.id}',
                      url: photoUrl,
                      storagePath: capsule.photoPath,
                      radius: 20,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              CozyEntrance(
                delayMs: reveal ? 320 : 0,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: palette.cardBorder, width: 1.2),
                  ),
                  child: Text(
                    capsule.messageBody ?? '',
                    style: text.bodyLarge?.copyWith(height: 1.65),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Keep Close 💕'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CapsuleComposerSheet extends StatefulWidget {
  const _CapsuleComposerSheet({required this.media});

  final DearlyMediaService? media;

  @override
  State<_CapsuleComposerSheet> createState() => _CapsuleComposerSheetState();
}

class _CapsuleComposerSheetState extends State<_CapsuleComposerSheet> {
  final _titleController = TextEditingController();
  final _occasionController = TextEditingController(
    text: TimeCapsuleLogic.occasionPresets.first,
  );
  final _bodyController = TextEditingController();
  late DateTime _unlockAt = _defaultUnlockDate();
  XFile? _photoFile;
  Uint8List? _photoBytes;

  static DateTime _defaultUnlockDate() {
    final target = DateTime.now().add(const Duration(days: 7));
    return DateTime(target.year, target.month, target.day, 9, 0);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _occasionController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _titleController.text.trim().isNotEmpty &&
      _bodyController.text.trim().isNotEmpty &&
      _unlockAt.isAfter(DateTime.now());

  Future<void> _pickUnlockDateTime() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      useRootNavigator: true,
      initialDate: _unlockAt.isAfter(now)
          ? _unlockAt
          : now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: DateTime(now.year + 15),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      useRootNavigator: true,
      initialTime: TimeOfDay(hour: _unlockAt.hour, minute: _unlockAt.minute),
    );
    if (!mounted) return;
    final time = pickedTime ?? const TimeOfDay(hour: 9, minute: 0);
    setState(() {
      _unlockAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final media = widget.media;
    if (media == null) return;
    final file = await media.pickCompressedImage(source: source);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _photoFile = file;
      _photoBytes = bytes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Seal a Time Capsule 💌', style: text.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Your partner won’t be able to peek at the letter or photo until unlock time.',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 14),
                Text('Occasion', style: text.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in TimeCapsuleLogic.occasionPresets)
                      ChoiceChip(
                        label: Text(preset),
                        selected: _occasionController.text.trim() == preset,
                        selectedColor: palette.selectionGlow,
                        onSelected: (_) => setState(() {
                          _occasionController.text = preset;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _occasionController,
                  maxLength: TimeCapsule.maxOccasionLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Occasion label',
                    hintText: 'Open on our 6th Monthsary',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _titleController,
                  maxLength: TimeCapsule.maxTitleLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Envelope title',
                    hintText: 'A tiny note for future us…',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bodyController,
                  maxLength: TimeCapsule.maxBodyLength,
                  minLines: 4,
                  maxLines: 7,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Your letter',
                    hintText: 'Write something sweet for the future…',
                    alignLabelWithHint: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                Text('Unlock date & time', style: text.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('+1 Week'),
                      onPressed: () {
                        final t = DateTime.now().add(const Duration(days: 7));
                        setState(
                          () => _unlockAt = DateTime(t.year, t.month, t.day, 9),
                        );
                      },
                    ),
                    ActionChip(
                      label: const Text('+1 Month'),
                      onPressed: () {
                        final t = DateTime.now().add(const Duration(days: 30));
                        setState(
                          () => _unlockAt = DateTime(t.year, t.month, t.day, 9),
                        );
                      },
                    ),
                    ActionChip(
                      label: const Text('+6 Months'),
                      onPressed: () {
                        final t = DateTime.now().add(const Duration(days: 180));
                        setState(
                          () => _unlockAt = DateTime(t.year, t.month, t.day, 9),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickUnlockDateTime,
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text(
                    'Unlocks ${formatShortDate(_unlockAt)} · ${TimeOfDay.fromDateTime(_unlockAt).format(context)}',
                  ),
                ),
                const SizedBox(height: 12),
                if (_photoBytes != null) ...[
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.memory(
                          _photoBytes!,
                          height: 140,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IconButton.filled(
                          onPressed: () => setState(() {
                            _photoFile = null;
                            _photoBytes = null;
                          }),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ] else if (widget.media != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.gallery),
                          icon: const Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 18,
                          ),
                          label: const Text('Attach Photo (optional)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        tooltip: 'Take photo',
                        onPressed: () => _pickPhoto(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
                FilledButton.icon(
                  onPressed: _canSubmit
                      ? () => Navigator.of(context).pop((
                          title: _titleController.text.trim(),
                          occasionLabel: _occasionController.text.trim(),
                          messageBody: _bodyController.text.trim(),
                          unlockAt: _unlockAt,
                          photoFile: _photoFile,
                        ))
                      : null,
                  icon: const Icon(Icons.mail_lock_rounded),
                  label: const Text('Seal Time Capsule 💌'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
