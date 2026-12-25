import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../monthsary/presentation/widgets/anniversary_monthsary_helper.dart';
import '../../../onboarding/domain/couple_models.dart';
import '../../domain/dashboard_models.dart';

class CountdownSection extends StatelessWidget {
  const CountdownSection({
    super.key,
    required this.coupleType,
    required this.anniversaryDate,
    this.celebrateMonthsary = false,
    required this.countdowns,
    required this.onAddCountdown,
    required this.onEditCountdown,
    required this.onDeleteCountdown,
    this.onUpdateAnniversary,
  });

  final CoupleType coupleType;
  final DateTime? anniversaryDate;
  final bool celebrateMonthsary;
  final List<CoupleCountdown> countdowns;
  final Future<void> Function({
    required String title,
    required DateTime targetDate,
    required String iconEmoji,
    required bool isPrimary,
  })
  onAddCountdown;
  final Future<void> Function({
    required String id,
    required String title,
    required DateTime targetDate,
    required String iconEmoji,
    required bool isPrimary,
  })
  onEditCountdown;
  final Future<void> Function(String id) onDeleteCountdown;
  final Future<void> Function({
    DateTime? anniversaryDate,
    required bool celebrateMonthsary,
  })?
  onUpdateAnniversary;

  Future<void> _openAnniversaryEditor(BuildContext context) async {
    final onUpdate = onUpdateAnniversary;
    if (onUpdate == null) return;
    context.selectionFeedback();
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _AnniversaryEditorSheet(
        initialAnniversary: anniversaryDate,
        initialCelebrateMonthsary: celebrateMonthsary,
        onSave: onUpdate,
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context, {
    CoupleCountdown? existing,
  }) async {
    context.selectionFeedback();
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _CountdownEditorSheet(
        coupleType: coupleType,
        existing: existing,
        isFirstCountdown: countdowns.isEmpty,
        onSave: (title, targetDate, iconEmoji, isPrimary) {
          if (existing != null) {
            return onEditCountdown(
              id: existing.id,
              title: title,
              targetDate: targetDate,
              iconEmoji: iconEmoji,
              isPrimary: isPrimary,
            );
          }
          return onAddCountdown(
            title: title,
            targetDate: targetDate,
            iconEmoji: iconEmoji,
            isPrimary: isPrimary,
          );
        },
        onDelete: existing == null
            ? null
            : () => onDeleteCountdown(existing.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final daysTogether = CountdownMath.daysTogether(anniversaryDate);
    final nextAnniversaryDays = anniversaryDate == null
        ? null
        : CountdownMath.daysUntilNextAnniversary(anniversaryDate!);
    final featured = CountdownMath.selectFeatured(countdowns);
    final isLdr = coupleType == CoupleType.longDistance;

    final showAnniversary = !isLdr && daysTogether != null;
    final remaining = countdowns.where(
      (item) => showAnniversary || item.id != featured?.id,
    );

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
                    Text(
                      coupleType.countdownHeroPrompt,
                      style: text.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${coupleType.emoji} ${coupleType.label}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => _openEditor(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (showAnniversary)
            _CountdownHero(
              icon: coupleType.emoji,
              headline: 'Day $daysTogether together',
              detail: nextAnniversaryDays == 0
                  ? 'Happy Anniversary today! 🎉'
                  : nextAnniversaryDays == 1
                  ? '1 day until next anniversary'
                  : '$nextAnniversaryDays days until next anniversary',
              caption: 'Since ${formatShortDate(anniversaryDate!)}',
              onTap: onUpdateAnniversary != null
                  ? () => _openAnniversaryEditor(context)
                  : null,
            )
          else if (featured != null)
            _CountdownHero(
              icon: featured.iconEmoji,
              headline: switch (featured.daysRemaining()) {
                0 => 'Today!',
                1 => '1 day',
                final d when d > 1 => '$d days',
                final d => '${d.abs()}d ago',
              },
              detail: featured.title,
              caption: [
                formatShortDate(featured.targetDate),
                if (daysTogether != null) 'Day $daysTogether together',
              ].join(' · '),
              onTap: () => _openEditor(context, existing: featured),
            )
          else
            _EmptyCountdownPrompt(
              coupleType: coupleType,
              daysTogether: daysTogether,
              onAdd: () => _openEditor(context),
            ),
          if (remaining.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final item in remaining)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _CountdownRow(
                  countdown: item,
                  onTap: () => _openEditor(context, existing: item),
                ),
              ),
          ] else if (showAnniversary) ...[
            const SizedBox(height: 12),
            Material(
              color: palette.surfaceSoft.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: () => _openEditor(context),
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Text(
                        coupleType.defaultCountdownEmoji,
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Add a custom countdown for trips, dates, or birthdays',
                          style: text.bodySmall,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: palette.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

const _tabular = [FontFeature.tabularFigures()];

class _CountdownHero extends StatelessWidget {
  const _CountdownHero({
    required this.icon,
    required this.headline,
    required this.detail,
    required this.caption,
    this.onTap,
  });

  final String icon;
  final String headline;
  final String detail;
  final String caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final number = Text(
      headline,
      style: text.headlineSmall?.copyWith(
        color: p.emphasis,
        fontFeatures: _tabular,
      ),
    );

    return _CountdownSurface(
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: p.cardSurface,
            child: Text(icon, style: const TextStyle(fontSize: 22)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (context.reduceMotion)
                  number
                else
                  RepaintBoundary(
                    child: number
                        .animate(key: ValueKey(headline))
                        .fadeIn(duration: 300.ms)
                        .slideY(begin: .15, end: 0, curve: Curves.easeOutCubic),
                  ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: text.titleSmall?.copyWith(fontFeatures: _tabular),
                ),
                const SizedBox(height: 3),
                Text(
                  caption,
                  style: text.bodySmall?.copyWith(fontFeatures: _tabular),
                ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(Icons.chevron_right_rounded, color: p.emphasis, size: 18),
        ],
      ),
    );
  }
}

class _CountdownSurface extends StatelessWidget {
  const _CountdownSurface({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final flat = !context.dearlyGraphicsQuality.enableShadows;
    return Container(
      padding: const EdgeInsets.all(1.6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        color: p.cardBorder,
        gradient: flat
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [p.primary, p.cardBorder, p.accentGlow, p.primary],
              ),
      ),
      child: Material(
        color: p.cardSurface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            color: flat ? p.surfaceSoft : null,
            gradient: flat
                ? null
                : LinearGradient(
                    colors: [
                      p.surfaceSoft,
                      p.accentGlow.withValues(alpha: .35),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
  }
}

class _EmptyCountdownPrompt extends StatelessWidget {
  const _EmptyCountdownPrompt({
    required this.coupleType,
    required this.daysTogether,
    required this.onAdd,
  });

  final CoupleType coupleType;
  final int? daysTogether;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final visit = coupleType == CoupleType.longDistance;
    final message = switch ((visit, daysTogether)) {
      (true, final days?) =>
        'Day $days together — add your reunion date to count down live.',
      (true, null) =>
        'Add your next visit date to count down every day together.',
      _ => 'Track upcoming dates, anniversaries, trips, or milestones.',
    };
    return _CountdownSurface(
      child: Column(
        children: [
          Text(
            visit ? '✈️' : coupleType.defaultCountdownEmoji,
            style: const TextStyle(fontSize: 30),
          ),
          const SizedBox(height: 8),
          Text(
            visit
                ? 'When do you see each other next?'
                : 'Count down to something sweet',
            textAlign: TextAlign.center,
            style: text.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(fontFeatures: _tabular),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onAdd,
            icon: Icon(
              visit ? Icons.calendar_today_rounded : Icons.add_rounded,
              size: 18,
            ),
            label: Text(
              visit ? 'Set Next Visit Date' : 'Add Countdown',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownRow extends StatelessWidget {
  const _CountdownRow({required this.countdown, required this.onTap});

  final CoupleCountdown countdown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Material(
      color: palette.surfaceSoft.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: countdown.isPrimary ? palette.primary : palette.cardBorder,
            ),
          ),
          child: Row(
            children: [
              Text(countdown.iconEmoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            countdown.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleSmall,
                          ),
                        ),
                        if (countdown.isPrimary) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.star_rounded,
                            size: 15,
                            color: palette.primaryDeep,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      formatShortDate(countdown.targetDate),
                      style: text.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  countdown.badgeLabel(),
                  style: text.labelSmall?.copyWith(
                    fontFeatures: _tabular,
                    color: palette.emphasis,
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

class _CountdownEditorSheet extends StatefulWidget {
  const _CountdownEditorSheet({
    required this.coupleType,
    required this.existing,
    required this.isFirstCountdown,
    required this.onSave,
    this.onDelete,
  });

  final CoupleType coupleType;
  final CoupleCountdown? existing;
  final bool isFirstCountdown;
  final Future<void> Function(
    String title,
    DateTime targetDate,
    String iconEmoji,
    bool isPrimary,
  )
  onSave;
  final Future<void> Function()? onDelete;

  @override
  State<_CountdownEditorSheet> createState() => _CountdownEditorSheetState();
}

class _CountdownEditorSheetState extends State<_CountdownEditorSheet> {
  late final TextEditingController _titleController;
  late DateTime _targetDate;
  late String _iconEmoji;
  late bool _isPrimary;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(
      text:
          existing?.title ??
          (widget.isFirstCountdown
              ? widget.coupleType.defaultCountdownTitle
              : ''),
    );
    _targetDate =
        existing?.targetDate ??
        CountdownMath.dateOnly(DateTime.now().add(const Duration(days: 14)));
    _iconEmoji = existing?.iconEmoji ?? widget.coupleType.defaultCountdownEmoji;
    _isPrimary = existing?.isPrimary ?? widget.isFirstCountdown;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate,
      firstDate: DateTime(now.year - 25),
      lastDate: DateTime(now.year + 25),
    );
    if (picked != null && mounted) {
      setState(() => _targetDate = CountdownMath.dateOnly(picked));
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Please enter a title for your countdown.');
      return;
    }
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(title, _targetDate, _iconEmoji, _isPrimary);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Couldn’t save countdown right now. Try again!';
      });
    }
  }

  Future<void> _delete() async {
    final onDelete = widget.onDelete;
    if (onDelete == null || _saving) return;
    setState(() => _saving = true);
    try {
      await onDelete();
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Couldn’t delete countdown right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 4, 24, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'New Countdown' : 'Edit Countdown',
              style: text.titleLarge,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final emoji in CoupleCountdown.iconPresets)
                  ChoiceChip(
                    label: Text(emoji, style: const TextStyle(fontSize: 18)),
                    selected: _iconEmoji == emoji,
                    onSelected: (_) {
                      context.selectionFeedback();
                      setState(() => _iconEmoji = emoji);
                    },
                    selectedColor: palette.surfaceSoft,
                    side: BorderSide(
                      color: _iconEmoji == emoji
                          ? palette.primary
                          : palette.cardBorder,
                    ),
                    shape: const StadiumBorder(),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              maxLength: CoupleCountdown.maxTitleLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Title',
                hintText: widget.coupleType.defaultCountdownTitle,
                errorText: _error,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_month_rounded, size: 18),
              label: Text('Date: ${formatShortDate(_targetDate)}'),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              value: _isPrimary,
              onChanged: (v) => setState(() => _isPrimary = v),
              contentPadding: EdgeInsets.zero,
              title: Text('Pin as primary countdown', style: text.titleSmall),
              subtitle: Text(
                'Highlights this date at the top of your card',
                style: text.bodySmall,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                _saving
                    ? 'Saving…'
                    : widget.existing == null
                    ? 'Save Countdown'
                    : 'Update Countdown',
              ),
            ),
            if (widget.onDelete != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _saving ? null : _delete,
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Delete Countdown'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnniversaryEditorSheet extends StatefulWidget {
  const _AnniversaryEditorSheet({
    required this.initialAnniversary,
    required this.initialCelebrateMonthsary,
    required this.onSave,
  });

  final DateTime? initialAnniversary;
  final bool initialCelebrateMonthsary;
  final Future<void> Function({
    DateTime? anniversaryDate,
    required bool celebrateMonthsary,
  })
  onSave;

  @override
  State<_AnniversaryEditorSheet> createState() =>
      _AnniversaryEditorSheetState();
}

class _AnniversaryEditorSheetState extends State<_AnniversaryEditorSheet> {
  DateTime? _anniversaryDate;
  late bool _celebrateMonthsary;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _anniversaryDate = widget.initialAnniversary;
    _celebrateMonthsary = widget.initialCelebrateMonthsary;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _anniversaryDate ?? now,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _anniversaryDate = CountdownMath.dateOnly(picked));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        anniversaryDate: _anniversaryDate,
        celebrateMonthsary: _anniversaryDate != null && _celebrateMonthsary,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Couldn’t save anniversary details right now.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Anniversary & Monthsary', style: text.titleLarge),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.favorite_border_rounded, size: 18),
              label: Text(
                _anniversaryDate != null
                    ? 'Anniversary: ${formatShortDate(_anniversaryDate!)}'
                    : 'Pick anniversary date',
              ),
            ),
            if (_anniversaryDate != null) ...[
              const SizedBox(height: 14),
              AnniversaryMonthsaryHelper(
                anniversaryDate: _anniversaryDate!,
                celebrateMonthsary: _celebrateMonthsary,
                onCelebrateMonthsaryChanged: (v) =>
                    setState(() => _celebrateMonthsary = v),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: text.bodySmall?.copyWith(color: palette.primaryDeep),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
