import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/storage/dearly_media_service.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/dearly_icons.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/dearly_avatar.dart';
import '../../../core/widgets/dismissible_tip_banner.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../../core/widgets/photo_preview.dart';
import '../../../core/widgets/profile_preview_sheet.dart';
import '../../../core/widgets/swipe_section.dart';
import '../../../core/widgets/pastel_selector.dart';
import '../../home/domain/dashboard_models.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../domain/monthsary_models.dart';
import 'monthsary_providers.dart';
import 'widgets/monthsary_home_card.dart';

class MonthsaryHubScreen extends ConsumerStatefulWidget {
  const MonthsaryHubScreen({super.key});

  @override
  ConsumerState<MonthsaryHubScreen> createState() => _MonthsaryHubScreenState();
}

class _MonthsaryHubScreenState extends ConsumerState<MonthsaryHubScreen> {
  int? _selectedMonthNumber;
  int _section = 0;
  int? _editingMonth;
  String? _loadedEntryId;
  final _drafts = <int, (String, String, String)>{};

  void _selectSection(int index) {
    FocusScope.of(context).unfocus();
    setState(() => _section = index);
  }

  bool _ensuringMonth = false;
  bool _savingNotes = false;
  bool _uploadingPhoto = false;

  final _planController = TextEditingController();
  final _ideasController = TextEditingController();
  final _todoController = TextEditingController();

  @override
  void dispose() {
    _planController.dispose();
    _ideasController.dispose();
    _todoController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _syncControllersForEntry(int month, MonthsaryEntry? entry) {
    final previous = _editingMonth;
    if (previous == month && _loadedEntryId == entry?.id) return;
    if (previous != null &&
        (previous != month ||
            _planController.text.isNotEmpty ||
            _ideasController.text.isNotEmpty ||
            _todoController.text.isNotEmpty)) {
      _drafts[previous] = (
        _planController.text,
        _ideasController.text,
        _todoController.text,
      );
    }
    _editingMonth = month;
    _loadedEntryId = entry?.id;
    final draft = _drafts.remove(month);
    _planController.text = draft?.$1 ?? entry?.planSummary ?? '';
    _ideasController.text = draft?.$2 ?? entry?.ideasNotes ?? '';
    _todoController.text = draft?.$3 ?? '';
  }

  Future<void> _selectMonth(int monthNumber, DateTime anniversaryDate) async {
    if (_editingMonth == monthNumber) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedMonthNumber = monthNumber;
    });

    final entries =
        ref.read(monthsaryEntriesProvider).asData?.value ?? const [];
    final exists = entries.any((e) => e.monthNumber == monthNumber);
    if (!exists && !_ensuringMonth) {
      setState(() => _ensuringMonth = true);
      try {
        await ref
            .read(monthsaryEntriesProvider.notifier)
            .ensureMonth(
              monthNumber: monthNumber,
              targetDate: MonthsaryMath.dateForMonthNumber(
                anniversaryDate,
                monthNumber,
              ),
            );
      } catch (_) {
        _showSnack('Couldn’t open Month $monthNumber right now.');
      } finally {
        if (mounted) setState(() => _ensuringMonth = false);
      }
    }
  }

  Future<MonthsaryEntry?> _ensureCurrentEntry(
    int monthNumber,
    DateTime anniversaryDate,
  ) async {
    final entries =
        ref.read(monthsaryEntriesProvider).asData?.value ?? const [];
    for (final e in entries) {
      if (e.monthNumber == monthNumber) return e;
    }
    return ref
        .read(monthsaryEntriesProvider.notifier)
        .ensureMonth(
          monthNumber: monthNumber,
          targetDate: MonthsaryMath.dateForMonthNumber(
            anniversaryDate,
            monthNumber,
          ),
        );
  }

  Future<void> _saveNotes(int monthNumber, DateTime anniversaryDate) async {
    if (_savingNotes) return;
    FocusScope.of(context).unfocus();
    final plan = _planController.text;
    final ideas = _ideasController.text;
    setState(() => _savingNotes = true);
    try {
      final entry = await _ensureCurrentEntry(monthNumber, anniversaryDate);
      if (entry == null) return;
      await ref
          .read(monthsaryEntriesProvider.notifier)
          .updateNotes(entryId: entry.id, planSummary: plan, ideasNotes: ideas);
      _showSnack('Monthsary notes saved 💕');
    } catch (_) {
      _showSnack('Couldn’t save notes right now.');
    } finally {
      if (mounted) setState(() => _savingNotes = false);
    }
  }

  Future<void> _addTodo(int monthNumber, DateTime anniversaryDate) async {
    final title = _todoController.text.trim();
    if (title.isEmpty) return;
    FocusScope.of(context).unfocus();
    _todoController.clear();
    try {
      final entry = await _ensureCurrentEntry(monthNumber, anniversaryDate);
      if (entry == null) return;
      await ref
          .read(monthsaryItemsProvider.notifier)
          .addTodo(entryId: entry.id, title: title);
    } catch (_) {
      _showSnack('Couldn’t add task right now.');
    }
  }

  Future<void> _openAddGiftSheet(
    int monthNumber,
    DateTime anniversaryDate,
  ) async {
    final result = await _AddGiftSurpriseSheet.show(context);
    if (result == null || !mounted) return;
    try {
      final entry = await _ensureCurrentEntry(monthNumber, anniversaryDate);
      if (entry == null) return;
      await ref
          .read(monthsaryItemsProvider.notifier)
          .addGiftSurprise(
            entryId: entry.id,
            itemType: result.itemType,
            title: result.title,
            url: result.url,
            photoFile: result.photoFile,
            note: result.note,
          );
      _showSnack('${result.itemType.label} saved ${result.itemType.emoji}');
    } catch (e) {
      _showSnack(
        e is StateError
            ? e.message
            : 'Couldn’t save that gift right now. Please try again.',
      );
    }
  }

  Future<void> _pickAndUploadPhoto(
    int monthNumber,
    DateTime anniversaryDate,
  ) async {
    if (_uploadingPhoto) return;
    final media = ref.read(dearlyMediaServiceProvider);
    if (media == null) {
      _showSnack('Photo uploads require an active cloud connection.');
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Proof Picture 📸',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded),
                title: const Text('Take a Photo'),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    final file = await media.pickCompressedImage(source: source);
    if (file == null || !mounted) return;

    setState(() => _uploadingPhoto = true);
    try {
      final entry = await _ensureCurrentEntry(monthNumber, anniversaryDate);
      if (entry == null) return;
      await ref
          .read(monthsaryItemsProvider.notifier)
          .addProofPhoto(
            entryId: entry.id,
            file: file,
            title: 'Month $monthNumber memory',
          );
      _showSnack('Proof photo added 📸💕');
    } catch (e) {
      _showSnack(
        e is StateError
            ? e.message
            : 'Couldn’t upload photo right now. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _launchGiftUrl(String? rawUrl) async {
    if (rawUrl == null || rawUrl.trim().isEmpty) return;
    var normalized = rawUrl.trim();
    if (!normalized.startsWith('http://') &&
        !normalized.startsWith('https://')) {
      normalized = 'https://$normalized';
    }
    final uri = Uri.tryParse(normalized);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      _showSnack('That link doesn’t look like a valid web address.');
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        _showSnack('Couldn’t open that link on this device.');
      }
    } catch (_) {
      _showSnack('Couldn’t open that link right now.');
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(monthsaryEntriesProvider.notifier).refresh(),
      ref.read(monthsaryItemsProvider.notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final couple = session?.couple;
    final anniversary = couple?.anniversaryDate;

    final entriesAsync = ref.watch(monthsaryEntriesProvider);
    final itemsAsync = ref.watch(monthsaryItemsProvider);
    final entries = entriesAsync.asData?.value ?? const <MonthsaryEntry>[];
    final allItems = itemsAsync.asData?.value ?? const <MonthsaryItem>[];

    if (anniversary == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Monthsary Hub'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
        ),
        body: DearlyBackground(
          ambient: true,
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: PastelCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DearlyIcon(DearlyGlyph.gift, size: 40),
                      const SizedBox(height: 12),
                      Text(
                        'Set your anniversary date first',
                        style: text.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Add your anniversary date in Settings → Our Space so Dearly can track every Monthsary automatically.',
                        style: text.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => context.push('/settings'),
                        child: const Text('Open Settings'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final nextInfo = MonthsaryMath.nextMonthsary(anniversary);
    final activeMonth = _selectedMonthNumber ?? nextInfo.monthNumber;
    final activeDate = MonthsaryMath.dateForMonthNumber(
      anniversary,
      activeMonth,
    );

    final highestMonth = [
      nextInfo.monthNumber + 1,
      activeMonth,
      for (final e in entries) e.monthNumber,
    ].reduce((a, b) => a > b ? a : b);
    final monthOptions = MonthsaryMath.buildMonthSelectorOrder(highestMonth);

    MonthsaryEntry? currentEntry;
    for (final e in entries) {
      if (e.monthNumber == activeMonth) {
        currentEntry = e;
        break;
      }
    }
    _syncControllersForEntry(activeMonth, currentEntry);

    final entryItems = currentEntry == null
        ? const <MonthsaryItem>[]
        : allItems.where((i) => i.entryId == currentEntry!.id).toList();
    final giftItems = entryItems.where((i) => i.itemType.isGift).toList();
    final proofPhotos = entryItems
        .where((i) => i.itemType == MonthsaryItemType.proofPhoto)
        .toList();
    final todos = entryItems
        .where((i) => i.itemType == MonthsaryItemType.todo)
        .toList();

    final daysDelta = CountdownMath.daysUntil(activeDate);
    final dateBadge = switch (daysDelta) {
      0 => 'Today! 🎉',
      1 => 'Tomorrow',
      final d when d > 1 => 'In $d days',
      final d => '${d.abs()}d ago',
    };

    final partner = session?.partnerProfile;
    final partnerPreview = partner == null
        ? null
        : ProfilePreviewData.fromUserProfile(
            partner,
            isSelf: false,
            isPartner: true,
          );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthsary Hub'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        actions: [
          if (partnerPreview != null)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: DearlyAvatar(
                avatarUrl: partner?.avatarUrl,
                size: 34,
                profilePreview: partnerPreview,
              ),
            ),
        ],
      ),
      body: DearlyBackground(
        ambient: true,
        child: SafeArea(
          child: RefreshIndicator(
            color: palette.primaryDeep,
            backgroundColor: palette.cardSurface,
            onRefresh: _refreshAll,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                const DismissibleTipBanner(
                  tipId: 'monthsary_hub_tip',
                  margin: EdgeInsets.only(bottom: 12),
                  text: 'Save gifts, proof photos, plans & prep tasks for each month together 🎀',
                ),
                ScrollingSegments(
                  labels: [
                    for (final m in monthOptions)
                      m == nextInfo.monthNumber ? 'Month $m ✨' : 'Month $m',
                  ],
                  index: monthOptions.indexOf(activeMonth),
                  onChanged: (i) => _selectMonth(monthOptions[i], anniversary),
                ),
                const SizedBox(height: 16),
                SwipeSection(
                  index: monthOptions.indexOf(activeMonth),
                  length: monthOptions.length,
                  onChanged: (i) => _selectMonth(monthOptions[i], anniversary),
                  child: CozyEntrance(
                    delayMs: 0,
                    child: PastelCard(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: palette.surfaceSoft,
                              shape: BoxShape.circle,
                              border: Border.all(color: palette.cardBorder),
                            ),
                            alignment: Alignment.center,
                            child: const DearlyIcon(DearlyGlyph.gift, size: 24),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${MonthsaryMath.ordinal(activeMonth)} Monthsary',
                                  style: text.headlineSmall,
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    MonthsaryBadge(label: dateBadge),
                                    Text(
                                      formatShortDate(activeDate),
                                      style: text.bodySmall,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                SwipeSection(
                  index: _section,
                  length: 3,
                  onChanged: _selectSection,
                  child: PastelSelector(
                    labels: const ['Gifts', 'Photos', 'Plan'],
                    selectedIndex: _section,
                    onChanged: _selectSection,
                  ),
                ),
                const SizedBox(height: 16),
                SwipeSection(
                  index: _section,
                  length: 3,
                  onChanged: _selectSection,
                  child: switch (_section) {
                    0 => CozyEntrance(
                      delayMs: 0,
                      child: PastelCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Gifts & Surprises',
                                        style: text.titleLarge,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Links, vouchers, gift photos & surprise notes',
                                        style: text.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () => _openAddGiftSheet(
                                    activeMonth,
                                    anniversary,
                                  ),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (giftItems.isEmpty)
                              Text(
                                'No gifts or surprises yet for Month $activeMonth. Tap Add to drop a link, voucher, photo, or sweet note 🎁',
                                style: text.bodySmall,
                              )
                            else
                              for (final item in giftItems) ...[
                                _GiftSurpriseCard(
                                  item: item,
                                  onOpenUrl: item.url != null
                                      ? () => _launchGiftUrl(item.url)
                                      : null,
                                  onDelete: () => ref
                                      .read(monthsaryItemsProvider.notifier)
                                      .deleteItem(item),
                                ),
                                const SizedBox(height: 8),
                              ],
                          ],
                        ),
                      ),
                    ),
                    1 => CozyEntrance(
                      delayMs: 0,
                      child: PastelCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Proof Photos',
                                        style: text.titleLarge,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Private snapshots saved just for you two',
                                        style: text.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _uploadingPhoto
                                      ? null
                                      : () => _pickAndUploadPhoto(
                                          activeMonth,
                                          anniversary,
                                        ),
                                  icon: _uploadingPhoto
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.add_a_photo_outlined,
                                          size: 18,
                                        ),
                                  label: Text(
                                    _uploadingPhoto ? 'Saving…' : 'Photo',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (proofPhotos.isEmpty)
                              Text(
                                'Snap a cute coffee date, selfie, or letter to prove Month $activeMonth happened 📸',
                                style: text.bodySmall,
                              )
                            else
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: proofPhotos.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 10,
                                      mainAxisSpacing: 10,
                                      childAspectRatio: .78,
                                    ),
                                itemBuilder: (context, index) {
                                  final photo = proofPhotos[index];
                                  return _ProofPhotoTile(
                                    item: photo,
                                    onDelete: () => ref
                                        .read(monthsaryItemsProvider.notifier)
                                        .deleteItem(photo),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    _ => CozyEntrance(
                      delayMs: 0,
                      child: PastelCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Plan & Ideas', style: text.titleLarge),
                            const SizedBox(height: 4),
                            Text(
                              'Co-plan dinner, outfits, letters, or mini surprises.',
                              style: text.bodySmall,
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _planController,
                              maxLength: MonthsaryEntry.maxPlanLength,
                              minLines: 2,
                              maxLines: 4,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Our plan for Month',
                                hintText:
                                    'Picnic at sunset, homemade pasta & movie…',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _ideasController,
                              maxLength: MonthsaryEntry.maxIdeasLength,
                              minLines: 2,
                              maxLines: 4,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                labelText: 'Ideas & sweet notes',
                                hintText: 'Little thoughts, backup plans, or memories…',
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: _savingNotes || _ensuringMonth
                                  ? null
                                  : () => _saveNotes(activeMonth, anniversary),
                              icon: const Icon(Icons.save_outlined, size: 18),
                              label: Text(
                                _savingNotes ? 'Saving…' : 'Save Notes',
                              ),
                            ),
                            const Divider(height: 28),
                            Text('Prep To-Do List', style: text.titleMedium),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _todoController,
                                    maxLength: MonthsaryItem.maxTitleLength,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) =>
                                        _addTodo(activeMonth, anniversary),
                                    decoration: const InputDecoration(
                                      hintText: 'Add a prep task…',
                                      counterText: '',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: () =>
                                      _addTodo(activeMonth, anniversary),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                  ),
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (todos.isEmpty)
                              Text(
                                'No prep tasks yet — add flowers, reservations, or snacks!',
                                style: text.bodySmall,
                              )
                            else
                              for (final todo in todos)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: palette.surfaceSoft.withValues(
                                        alpha: 0.5,
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: palette.cardBorder,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Checkbox(
                                          value: todo.isDone,
                                          onChanged: (_) => ref
                                              .read(
                                                monthsaryItemsProvider.notifier,
                                              )
                                              .toggleTodo(todo),
                                        ),
                                        Expanded(
                                          child: Text(
                                            todo.title,
                                            style: text.bodyMedium?.copyWith(
                                              color: palette.textPrimary,
                                              decoration: todo.isDone
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Delete task',
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: palette.textSecondary,
                                          ),
                                          onPressed: () => ref
                                              .read(
                                                monthsaryItemsProvider.notifier,
                                              )
                                              .deleteItem(todo),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GiftSurpriseCard extends ConsumerWidget {
  const _GiftSurpriseCard({
    required this.item,
    this.onOpenUrl,
    required this.onDelete,
  });

  final MonthsaryItem item;
  final VoidCallback? onOpenUrl;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final hasPhoto =
        item.itemType == MonthsaryItemType.giftPhoto &&
        item.storagePath != null;
    final signedAsync = hasPhoto
        ? ref.watch(signedMediaUrlProvider(item.storagePath))
        : const AsyncData<String?>(null);
    final photoUrl = signedAsync.asData?.value;

    void handleTap() {
      if (photoUrl != null) {
        PhotoPreview.openFullscreen(
          context,
          url: photoUrl,
          storagePath: item.storagePath,
          tag: 'monthsary-gift-${item.id}',
        );
      } else if (onOpenUrl != null) {
        onOpenUrl!();
      }
    }

    return CozyPressScale(
      enabled: photoUrl != null || onOpenUrl != null,
      child: Material(
        color: palette.surfaceSoft,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: (photoUrl != null || onOpenUrl != null) ? handleTap : null,
          child: Container(
            padding: const EdgeInsets.only(right: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.cardBorder),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 62,
                    child: hasPhoto && photoUrl != null
                        ? PhotoPreview(
                            url: photoUrl,
                            storagePath: item.storagePath,
                            tag: 'monthsary-gift-${item.id}',
                            radius: 0,
                          )
                        : Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(width: 12, color: palette.accentGlow),
                              Container(height: 12, color: palette.accentGlow),
                              CircleAvatar(
                                radius: 17,
                                backgroundColor: palette.cardSurface,
                                child: DearlyIcon(
                                  _giftGlyph(item.itemType),
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                  ),
                  VerticalDivider(width: 1, color: palette.cardBorder),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: text.titleMedium,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.itemType.label,
                            style: text.labelSmall?.copyWith(
                              color: palette.emphasis,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (item.note != null) ...[
                            const SizedBox(height: 3),
                            Text(item.note!, style: text.bodySmall),
                          ],
                          if (item.url != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.url!,
                              style: text.labelSmall?.copyWith(
                                color: palette.emphasis,
                                decoration: TextDecoration.underline,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (item.url != null)
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: palette.emphasis,
                    )
                  else if (photoUrl != null)
                    Icon(
                      Icons.fullscreen_rounded,
                      size: 20,
                      color: palette.emphasis,
                    ),
                  Center(
                    child: IconButton(
                      tooltip: 'Delete gift',
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: palette.textSecondary,
                      ),
                      onPressed: onDelete,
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

class _ProofPhotoTile extends ConsumerWidget {
  const _ProofPhotoTile({required this.item, required this.onDelete});

  final MonthsaryItem item;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final signedAsync = ref.watch(signedMediaUrlProvider(item.storagePath));
    final url = signedAsync.asData?.value;

    return CozyPressScale(
      enabled: url != null,
      child: GestureDetector(
        onTap: url == null
            ? null
            : () => PhotoPreview.openFullscreen(
                context,
                url: url,
                storagePath: item.storagePath,
                tag: 'monthsary-proof-${item.id}',
              ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(7, 7, 7, 0),
          decoration: BoxDecoration(
            color: palette.cardSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.cardBorder),
            boxShadow: context.dearlyGraphicsQuality.enableShadows
                ? [
                    BoxShadow(
                      color: palette.shadow,
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: ColoredBox(
                    color: palette.surfaceSoft,
                    child: url != null
                        ? PhotoPreview(
                            url: url,
                            storagePath: item.storagePath,
                            tag: 'monthsary-proof-${item.id}',
                            radius: 9,
                          )
                        : Center(
                            child: signedAsync.isLoading
                                ? const CircularProgressIndicator(
                                    strokeWidth: 2,
                                  )
                                : const Icon(Icons.photo_outlined),
                          ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: palette.emphasis,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete photo',
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GiftSurpriseDraft {
  const _GiftSurpriseDraft({
    required this.itemType,
    required this.title,
    this.url,
    this.photoFile,
    this.note,
  });

  final MonthsaryItemType itemType;
  final String title;
  final String? url;
  final XFile? photoFile;
  final String? note;
}

class _AddGiftSurpriseSheet extends ConsumerStatefulWidget {
  const _AddGiftSurpriseSheet();

  static Future<_GiftSurpriseDraft?> show(BuildContext context) {
    return showModalBottomSheet<_GiftSurpriseDraft>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const _AddGiftSurpriseSheet(),
    );
  }

  @override
  ConsumerState<_AddGiftSurpriseSheet> createState() =>
      _AddGiftSurpriseSheetState();
}

class _AddGiftSurpriseSheetState extends ConsumerState<_AddGiftSurpriseSheet> {
  MonthsaryItemType _selectedType = MonthsaryItemType.giftLink;
  final _titleController = TextEditingController();
  final _urlController = TextEditingController();
  final _noteController = TextEditingController();
  XFile? _pickedPhoto;
  Uint8List? _photoBytes;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final media = ref.read(dearlyMediaServiceProvider);
    if (media == null) {
      setState(
        () => _error = 'Photo uploads require an active cloud connection.',
      );
      return;
    }
    try {
      final file = await media.pickCompressedImage(source: source);
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedPhoto = file;
        _photoBytes = bytes;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn’t load that photo.');
    }
  }

  void _submit() {
    final title = _titleController.text.trim();
    final url = _urlController.text.trim();
    final note = _noteController.text.trim();

    if (title.isEmpty) {
      setState(() => _error = 'Please enter a title.');
      return;
    }
    if (_selectedType == MonthsaryItemType.giftLink && url.isEmpty) {
      setState(() => _error = 'Please paste a URL for this gift link.');
      return;
    }
    if (_selectedType == MonthsaryItemType.giftPhoto && _pickedPhoto == null) {
      setState(() => _error = 'Please attach a photo for this gift.');
      return;
    }
    if (_selectedType == MonthsaryItemType.giftNote && note.isEmpty) {
      setState(() => _error = 'Write a sweet surprise note to save.');
      return;
    }

    Navigator.of(context).pop(
      _GiftSurpriseDraft(
        itemType: _selectedType,
        title: title,
        url: url.isEmpty ? null : url,
        photoFile: _pickedPhoto,
        note: note.isEmpty ? null : note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 4, 24, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add Gift or Surprise', style: text.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in MonthsaryItemType.giftTypes)
                ChoiceChip(
                  showCheckmark: false,
                  avatar: DearlyIcon(_giftGlyph(type), size: 18),
                  label: Text(type.label),
                  selected: _selectedType == type,
                  onSelected: (_) {
                    context.selectionFeedback();
                    setState(() {
                      _selectedType = type;
                      _error = null;
                    });
                  },
                  selectedColor: palette.surfaceSoft,
                  side: BorderSide(
                    color: _selectedType == type
                        ? palette.primary
                        : palette.cardBorder,
                  ),
                  shape: const StadiumBorder(),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _titleController,
            maxLength: MonthsaryItem.maxTitleLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Title',
              hintText: switch (_selectedType) {
                MonthsaryItemType.giftLink =>
                  'e.g. Matching plushies, Spotify playlist',
                MonthsaryItemType.giftCard =>
                  'e.g. Boba voucher, Cozy cafe gift card',
                MonthsaryItemType.giftPhoto =>
                  'e.g. Handmade bouquet, Handwritten card',
                MonthsaryItemType.giftNote =>
                  'e.g. Surprise movie night coupon',
                _ => 'Title',
              },
            ),
          ),
          if (_selectedType == MonthsaryItemType.giftLink ||
              _selectedType == MonthsaryItemType.giftCard) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _urlController,
              maxLength: MonthsaryItem.maxUrlLength,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: _selectedType == MonthsaryItemType.giftLink
                    ? 'URL'
                    : 'Voucher link (optional)',
                hintText: 'https://…',
              ),
            ),
          ],
          if (_selectedType == MonthsaryItemType.giftPhoto) ...[
            const SizedBox(height: 10),
            if (_photoBytes != null)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.memory(
                      _photoBytes!,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filled(
                      tooltip: 'Remove photo',
                      onPressed: () => setState(() {
                        _pickedPhoto = null;
                        _photoBytes = null;
                      }),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded, size: 18),
                      label: const Text('Gallery'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_rounded, size: 18),
                      label: const Text('Camera'),
                    ),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _noteController,
            maxLength: MonthsaryItem.maxNoteLength,
            minLines: _selectedType == MonthsaryItemType.giftNote ? 3 : 1,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: _selectedType == MonthsaryItemType.giftNote
                  ? 'Surprise note'
                  : _selectedType == MonthsaryItemType.giftCard
                  ? 'Code / details (optional)'
                  : 'Short note (optional)',
              hintText: _selectedType == MonthsaryItemType.giftNote
                  ? 'Redeemable anytime for a sunset picnic & dessert…'
                  : 'Color, size, voucher code, or sweet note',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: text.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _submit,
            child: Text('Save ${_selectedType.label}'),
          ),
        ],
      ),
    );
  }
}

DearlyGlyph _giftGlyph(MonthsaryItemType type) => switch (type) {
  MonthsaryItemType.giftCard => DearlyGlyph.voucher,
  MonthsaryItemType.giftPhoto ||
  MonthsaryItemType.proofPhoto => DearlyGlyph.photos,
  MonthsaryItemType.giftNote => DearlyGlyph.letter,
  MonthsaryItemType.giftLink => DearlyGlyph.link,
  MonthsaryItemType.todo => DearlyGlyph.bucket,
  MonthsaryItemType.idea => DearlyGlyph.star,
};
