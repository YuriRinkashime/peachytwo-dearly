import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/storage/dearly_media_service.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/pastel_card.dart';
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
  String? _loadedEntryId;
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

  void _syncControllersForEntry(MonthsaryEntry? entry) {
    if (entry == null) {
      if (_loadedEntryId != null) {
        _loadedEntryId = null;
        _planController.text = '';
        _ideasController.text = '';
      }
      return;
    }
    if (_loadedEntryId != entry.id) {
      _loadedEntryId = entry.id;
      _planController.text = entry.planSummary;
      _ideasController.text = entry.ideasNotes;
    }
  }

  Future<void> _selectMonth(int monthNumber, DateTime anniversaryDate) async {
    if (_selectedMonthNumber == monthNumber) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedMonthNumber = monthNumber;
      _loadedEntryId = null;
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
    setState(() => _savingNotes = true);
    try {
      final entry = await _ensureCurrentEntry(monthNumber, anniversaryDate);
      if (entry == null) return;
      await ref
          .read(monthsaryEntriesProvider.notifier)
          .updateNotes(
            entryId: entry.id,
            planSummary: _planController.text,
            ideasNotes: _ideasController.text,
          );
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

  Future<void> _openAddGiftLinkSheet(
    int monthNumber,
    DateTime anniversaryDate,
  ) async {
    final result = await _AddGiftLinkSheet.show(context);
    if (result == null || !mounted) return;
    try {
      final entry = await _ensureCurrentEntry(monthNumber, anniversaryDate);
      if (entry == null) return;
      await ref
          .read(monthsaryItemsProvider.notifier)
          .addGiftLink(
            entryId: entry.id,
            title: result.title,
            url: result.url,
            note: result.note,
          );
      _showSnack('Gift link saved 🎁');
    } catch (_) {
      _showSnack('Couldn’t add gift link right now.');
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
                      const Text('🎀', style: TextStyle(fontSize: 40)),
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
      for (final e in entries) e.monthNumber,
    ].reduce((a, b) => a > b ? a : b);
    final monthOptions = [for (var m = highestMonth; m >= 1; m--) m];

    MonthsaryEntry? currentEntry;
    for (final e in entries) {
      if (e.monthNumber == activeMonth) {
        currentEntry = e;
        break;
      }
    }
    _syncControllersForEntry(currentEntry);

    final entryItems = currentEntry == null
        ? const <MonthsaryItem>[]
        : allItems.where((i) => i.entryId == currentEntry!.id).toList();
    final giftLinks = entryItems
        .where((i) => i.itemType == MonthsaryItemType.giftLink)
        .toList();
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthsary Hub'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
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
                // Horizontal Month selector
                SizedBox(
                  height: 48,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: monthOptions.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final m = monthOptions[index];
                      final selected = m == activeMonth;
                      final isUpcoming = m == nextInfo.monthNumber;
                      return ChoiceChip(
                        label: Text(isUpcoming ? 'Month $m ✨' : 'Month $m'),
                        selected: selected,
                        onSelected: (_) => _selectMonth(m, anniversary),
                        selectedColor: palette.primary,
                        labelStyle: text.labelLarge?.copyWith(
                          color: selected
                              ? palette.onPrimary
                              : palette.textPrimary,
                        ),
                        side: BorderSide(
                          color: selected
                              ? palette.primary
                              : palette.cardBorder,
                        ),
                        shape: const StadiumBorder(),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),

                // Hero Summary Banner
                CozyEntrance(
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
                          child: const Text(
                            '🎀',
                            style: TextStyle(fontSize: 24),
                          ),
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
                const SizedBox(height: 16),

                // 1. Gift & Appreciation Links
                CozyEntrance(
                  delayMs: 55,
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
                                  Text(
                                    'Gift & Appreciation Links',
                                    style: text.titleLarge,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Wishlist finds, playlists, or surprise ideas',
                                    style: text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => _openAddGiftLinkSheet(
                                activeMonth,
                                anniversary,
                              ),
                              icon: const Icon(
                                Icons.add_link_rounded,
                                size: 18,
                              ),
                              label: const Text('Add'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (giftLinks.isEmpty)
                          Text(
                            'No gift links yet for Month $activeMonth. Tap Add to drop a sweet wishlist or appreciation link 🎁',
                            style: text.bodySmall,
                          )
                        else
                          for (final item in giftLinks) ...[
                            _GiftLinkCard(
                              item: item,
                              onTap: () => _launchGiftUrl(item.url),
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
                const SizedBox(height: 16),

                // 2. Proof Pictures
                CozyEntrance(
                  delayMs: 110,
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
                                  Text('Proof Photos', style: text.titleLarge),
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
                const SizedBox(height: 16),

                // 3. Plan, Ideas & Shared To-Do List
                CozyEntrance(
                  delayMs: 165,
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
                            hintText:
                                'Little thoughts, backup plans, or memories…',
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: _savingNotes || _ensuringMonth
                              ? null
                              : () => _saveNotes(activeMonth, anniversary),
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: Text(_savingNotes ? 'Saving…' : 'Save Notes'),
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
                                  border: Border.all(color: palette.cardBorder),
                                ),
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: todo.isDone,
                                      onChanged: (_) => ref
                                          .read(monthsaryItemsProvider.notifier)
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
                                          .read(monthsaryItemsProvider.notifier)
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GiftLinkCard extends StatelessWidget {
  const _GiftLinkCard({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  final MonthsaryItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return CozyPressScale(
      child: Material(
        color: palette.surfaceSoft,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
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
                    width: 46,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(width: 12, color: palette.accentGlow),
                        Container(height: 12, color: palette.accentGlow),
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: palette.cardSurface,
                          child: Icon(
                            Icons.card_giftcard_rounded,
                            size: 21,
                            color: palette.emphasis,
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
                          Text(
                            item.title,
                            style: text.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (item.note != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.note!,
                              style: text.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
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
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: palette.emphasis,
                  ),
                  Center(
                    child: IconButton(
                      tooltip: 'Delete link',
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
            : () => showDialog<void>(
                context: context,
                builder: (_) => Dialog(
                  backgroundColor: palette.cardSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                          child: InteractiveViewer(
                            child: Image.network(url, fit: BoxFit.contain),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                onDelete();
                              },
                              child: Text(
                                'Delete',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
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
                        ? Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.broken_image_outlined),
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

class _GiftLinkDraft {
  const _GiftLinkDraft({required this.title, required this.url, this.note});

  final String title;
  final String url;
  final String? note;
}

class _AddGiftLinkSheet extends StatefulWidget {
  const _AddGiftLinkSheet();

  static Future<_GiftLinkDraft?> show(BuildContext context) {
    return showModalBottomSheet<_GiftLinkDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _AddGiftLinkSheet(),
    );
  }

  @override
  State<_AddGiftLinkSheet> createState() => _AddGiftLinkSheetState();
}

class _AddGiftLinkSheetState extends State<_AddGiftLinkSheet> {
  final _titleController = TextEditingController();
  final _urlController = TextEditingController();
  final _noteController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    final url = _urlController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Please enter a title for the link.');
      return;
    }
    if (url.isEmpty) {
      setState(() => _error = 'Please paste a URL.');
      return;
    }
    Navigator.of(context).pop(
      _GiftLinkDraft(
        title: title,
        url: url,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 4, 24, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add Gift or Appreciation Link', style: text.titleLarge),
          const SizedBox(height: 14),
          TextField(
            controller: _titleController,
            maxLength: MonthsaryItem.maxTitleLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Title',
              hintText: 'e.g. Matching plushies, Spotify playlist',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _urlController,
            maxLength: MonthsaryItem.maxUrlLength,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'URL',
              hintText: 'https://…',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _noteController,
            maxLength: MonthsaryItem.maxNoteLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Short note (optional)',
              hintText: 'Color, size, or why it reminded me of you',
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
          FilledButton(onPressed: _submit, child: const Text('Save Link')),
        ],
      ),
    );
  }
}
