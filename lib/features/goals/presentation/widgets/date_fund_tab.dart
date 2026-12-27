import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../home/domain/dashboard_models.dart' show formatShortDate;
import '../../../onboarding/presentation/couple_state_provider.dart';
import '../../domain/goals_models.dart';
import '../goals_providers.dart';
import 'mason_jar.dart';

class DateFundTab extends ConsumerStatefulWidget {
  const DateFundTab({super.key});

  @override
  ConsumerState<DateFundTab> createState() => _DateFundTabState();
}

class _DateFundTabState extends ConsumerState<DateFundTab> {
  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openJarEditor({SavingsJar? existing}) async {
    final result =
        await showModalBottomSheet<
          ({
            String title,
            String emoji,
            String currency,
            double targetAmount,
            DateTime? targetDate,
            bool clearTargetDate,
          })
        >(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          showDragHandle: true,
          sheetAnimationStyle: context.sheetMotion,
          builder: (_) => _SavingsJarEditorSheet(existing: existing),
        );
    if (result == null || !mounted) return;
    try {
      if (existing == null) {
        await ref
            .read(savingsJarsProvider.notifier)
            .createJar(
              title: result.title,
              emoji: result.emoji,
              currency: result.currency,
              targetAmount: result.targetAmount,
              targetDate: result.targetDate,
            );
        _showSnack('Created savings jar ${result.emoji}');
      } else {
        await ref
            .read(savingsJarsProvider.notifier)
            .editJar(
              jarId: existing.id,
              title: result.title,
              emoji: result.emoji,
              currency: result.currency,
              targetAmount: result.targetAmount,
              targetDate: result.targetDate,
              clearTargetDate: result.clearTargetDate,
            );
        _showSnack('Savings jar updated ✨');
      }
    } catch (_) {
      _showSnack('Couldn’t save that jar right now. Try again.');
    }
  }

  Future<void> _openContributionSheet(
    SavingsJar jar, {
    required bool isWithdraw,
  }) async {
    final result = await showModalBottomSheet<({double amount, String note})>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: context.sheetMotion,
      builder: (_) => _ContributionLogSheet(jar: jar, isWithdraw: isWithdraw),
    );
    if (result == null || !mounted) return;
    context.impactFeedback(strong: !isWithdraw);
    try {
      final signedAmount = isWithdraw
          ? -result.amount.abs()
          : result.amount.abs();
      final res = await ref
          .read(savingsJarsProvider.notifier)
          .logContribution(
            jarId: jar.id,
            amount: signedAmount,
            note: result.note,
          );
      if (!mounted) return;
      if (res.treatsAwarded > 0) {
        _showSnack(
          'Milestone reached! +${res.treatsAwarded} Peach Treat earned 🍑✨',
        );
      } else if (isWithdraw) {
        _showSnack(
          'Withdrew ${SavingsJarMath.formatMoney(result.amount.abs(), currency: jar.currency)} from ${jar.title}',
        );
      } else {
        _showSnack(
          'Added ${SavingsJarMath.formatMoney(result.amount.abs(), currency: jar.currency)} to ${jar.title} ${jar.emoji}',
        );
      }
    } catch (_) {
      _showSnack('Couldn’t update jar balance right now. Try again.');
    }
  }

  Future<void> _confirmDeleteJar(SavingsJar jar) async {
    final confirm = await showDearlyDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this savings jar?'),
        content: Text(
          '“${jar.title}” and its contribution history will be removed.',
        ),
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
      await ref.read(savingsJarsProvider.notifier).deleteJar(jar.id);
      _showSnack('Savings jar deleted.');
    } catch (_) {
      _showSnack('Couldn’t delete that jar right now.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final savingsAsync = ref.watch(savingsJarsProvider);
    final hub = savingsAsync.asData?.value ?? const SavingsHubState();
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final myUserId = ref.watch(goalsCurrentUserIdProvider);
    final myName = (session?.profile?.nickname?.isNotEmpty ?? false)
        ? session!.profile!.nickname!
        : 'You';
    final partnerName = (session?.partnerProfile?.nickname?.isNotEmpty ?? false)
        ? session!.partnerProfile!.nickname!
        : 'Partner';

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final jarsById = {for (final j in hub.jars) j.id: j};

    final totalSaved = hub.jars.fold<double>(0, (s, j) => s + j.currentAmount);
    final primaryCurrency = hub.jars.isNotEmpty ? hub.jars.first.currency : '₱';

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
                  child: const Text('🫙', style: TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Shared Date Fund', style: text.labelMedium),
                      Text(
                        hub.jars.isEmpty
                            ? 'Create a jar'
                            : SavingsJarMath.formatMoney(
                                totalSaved,
                                currency: primaryCurrency,
                              ),
                        style: text.headlineSmall,
                      ),
                      Text(
                        hub.jars.length == 1
                            ? '1 active savings jar'
                            : '${hub.jars.length} active savings jars',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () {
                    context.impactFeedback();
                    _openJarEditor();
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('New Jar'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (savingsAsync.isLoading && hub.jars.isEmpty)
          PastelCard(
            child: Column(
              children: [
                CircularProgressIndicator(color: palette.primary),
                const SizedBox(height: 12),
                Text('Counting your date fund jars…', style: text.titleMedium),
              ],
            ),
          )
        else if (savingsAsync.hasError && hub.jars.isEmpty)
          PastelCard(
            child: Column(
              children: [
                Text('Couldn’t load Date Fund', style: text.titleMedium),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(savingsJarsProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try again'),
                ),
              ],
            ),
          )
        else if (hub.jars.isEmpty)
          PastelCard(
            child: Column(
              children: [
                const Text('🐷', style: TextStyle(fontSize: 38)),
                const SizedBox(height: 10),
                Text(
                  'Start saving for your next treat',
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Save up together for weekend getaways, fancy dinners, or anniversary surprises — earn +1 Peach Treat at every 25% milestone!',
                  style: text.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _openJarEditor(),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text('Create First Jar'),
                ),
              ],
            ),
          )
        else ...[
          for (var i = 0; i < hub.jars.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            CozyEntrance(
              key: ValueKey(hub.jars[i].id),
              delayMs: 38 + i * 28,
              child: _SavingsJarCard(
                jar: hub.jars[i],
                breakdown: SavingsJarMath.breakdownForJar(
                  logs: hub.logs,
                  jarId: hub.jars[i].id,
                  myUserId: myUserId,
                ),
                myName: myName,
                partnerName: partnerName,
                onDeposit: () =>
                    _openContributionSheet(hub.jars[i], isWithdraw: false),
                onWithdraw: () =>
                    _openContributionSheet(hub.jars[i], isWithdraw: true),
                onEdit: () => _openJarEditor(existing: hub.jars[i]),
                onDelete: () => _confirmDeleteJar(hub.jars[i]),
              ),
            ),
          ],
          if (hub.logs.isNotEmpty) ...[
            const SizedBox(height: 18),
            PastelCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 19,
                        color: palette.emphasis,
                      ),
                      const SizedBox(width: 8),
                      Text('Recent Activity', style: text.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < hub.logs.length && i < 12; i++) ...[
                    if (i > 0) const Divider(height: 16),
                    _SavingsLogRow(
                      log: hub.logs[i],
                      jar: jarsById[hub.logs[i].jarId],
                      contributorLabel: hub.logs[i].contributorId == myUserId
                          ? myName
                          : partnerName,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _SavingsJarCard extends StatelessWidget {
  const _SavingsJarCard({
    required this.jar,
    required this.breakdown,
    required this.myName,
    required this.partnerName,
    required this.onDeposit,
    required this.onWithdraw,
    required this.onEdit,
    required this.onDelete,
  });

  final SavingsJar jar;
  final SavingsContributorBreakdown breakdown;
  final String myName;
  final String partnerName;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return PastelCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MasonJar(progress: jar.progressFraction),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      jar.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${SavingsJarMath.formatMoney(jar.currentAmount, currency: jar.currency)} / ${SavingsJarMath.formatMoney(jar.targetAmount, currency: jar.currency)}',
                          style: text.labelLarge?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(jar.emoji),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: jar.isGoalReached
                                ? palette.primary
                                : palette.surfaceSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: palette.cardBorder),
                          ),
                          child: Text(
                            jar.isGoalReached
                                ? '100% 🎉'
                                : '${jar.progressPercent}%',
                            style: text.labelSmall?.copyWith(
                              color: jar.isGoalReached
                                  ? palette.onPrimary
                                  : palette.emphasis,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),

                        if (jar.targetDate != null)
                          Text(
                            '· By ${formatShortDate(jar.targetDate!)}',
                            style: text.bodySmall,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Jar options',
                onPressed: () => _showJarMenu(context),
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          if (breakdown.combined > 0) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '$myName: ${SavingsJarMath.formatMoney(breakdown.myTotal, currency: jar.currency)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '$partnerName: ${SavingsJarMath.formatMoney(breakdown.partnerTotal, currency: jar.currency)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: CozyPressScale(
                  child: FilledButton.icon(
                    onPressed: onDeposit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Deposit'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  onPressed: jar.currentAmount > 0 ? onWithdraw : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                  child: const Text('Withdraw'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showJarMenu(BuildContext context) async {
    final palette = context.dearlyPalette;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      sheetAnimationStyle: context.sheetMotion,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: Icon(Icons.edit_rounded, color: palette.emphasis),
                title: const Text('Edit jar details'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onEdit();
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: const Text('Delete jar'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onDelete();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavingsLogRow extends StatelessWidget {
  const _SavingsLogRow({
    required this.log,
    required this.jar,
    required this.contributorLabel,
  });

  final SavingsLog log;
  final SavingsJar? jar;
  final String contributorLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final currency = jar?.currency ?? '₱';
    final prefix = log.isDeposit ? '+' : '-';

    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: palette.surfaceSoft,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(jar?.emoji ?? '🫙', style: const TextStyle(fontSize: 16)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$contributorLabel · ${jar?.title ?? 'Savings Jar'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall,
              ),
              Text(
                log.hasNote
                    ? '${log.note} · ${formatShortDate(log.createdAt.toLocal())}'
                    : formatShortDate(log.createdAt.toLocal()),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$prefix${SavingsJarMath.formatMoney(log.amount.abs(), currency: currency)}',
          style: text.labelLarge?.copyWith(
            color: log.isDeposit ? palette.emphasis : palette.textSecondary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _SavingsJarEditorSheet extends StatefulWidget {
  const _SavingsJarEditorSheet({this.existing});

  final SavingsJar? existing;

  @override
  State<_SavingsJarEditorSheet> createState() => _SavingsJarEditorSheetState();
}

class _SavingsJarEditorSheetState extends State<_SavingsJarEditorSheet> {
  late final TextEditingController _titleController = TextEditingController(
    text: widget.existing?.title ?? '',
  );
  late final TextEditingController _targetController = TextEditingController(
    text: widget.existing != null
        ? widget.existing!.targetAmount.toStringAsFixed(0)
        : '',
  );
  late String _emoji = widget.existing?.emoji ?? '🫙';
  late String _currency = widget.existing?.currency ?? '₱';
  late DateTime? _targetDate = widget.existing?.targetDate;
  bool _clearedDate = false;

  @override
  void dispose() {
    _titleController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  double? get _parsedTarget {
    final cleaned = _targetController.text.replaceAll(',', '').trim();
    final value = double.tryParse(cleaned);
    if (value == null || value <= 0) return null;
    return value;
  }

  bool get _canSubmit =>
      _titleController.text.trim().isNotEmpty && _parsedTarget != null;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      useRootNavigator: true,
      initialDate: _targetDate ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: DateTime(now.year + 15),
    );
    if (picked != null && mounted) {
      setState(() {
        _targetDate = picked;
        _clearedDate = false;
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
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null
                    ? 'New Date Fund Jar 🫙'
                    : 'Edit Savings Jar',
                style: text.titleLarge,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in SavingsJar.emojiPresets)
                    ChoiceChip(
                      label: Text(e, style: const TextStyle(fontSize: 18)),
                      selected: _emoji == e,
                      selectedColor: palette.selectionGlow,
                      onSelected: (_) => setState(() => _emoji = e),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _titleController,
                maxLength: SavingsJar.maxTitleLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Jar name',
                  hintText: 'Japan Trip, Anniversary Dinner…',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Text('Currency', style: text.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final c in SavingsJar.currencyPresets)
                    ChoiceChip(
                      label: Text(c),
                      selected: _currency == c,
                      selectedColor: palette.selectionGlow,
                      onSelected: (_) => setState(() => _currency = c),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _targetController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Target amount ($_currency)',
                  hintText: '5000',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_rounded, size: 18),
                      label: Text(
                        _targetDate == null
                            ? 'Target date (optional)'
                            : 'By ${formatShortDate(_targetDate!)}',
                      ),
                    ),
                  ),
                  if (_targetDate != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Clear date',
                      onPressed: () => setState(() {
                        _targetDate = null;
                        _clearedDate = true;
                      }),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _canSubmit
                    ? () => Navigator.of(context).pop((
                        title: _titleController.text.trim(),
                        emoji: _emoji,
                        currency: _currency,
                        targetAmount: _parsedTarget!,
                        targetDate: _targetDate,
                        clearTargetDate: _clearedDate,
                      ))
                    : null,
                child: Text(
                  widget.existing == null ? 'Create Jar 🫙' : 'Save Changes',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContributionLogSheet extends StatefulWidget {
  const _ContributionLogSheet({required this.jar, required this.isWithdraw});

  final SavingsJar jar;
  final bool isWithdraw;

  @override
  State<_ContributionLogSheet> createState() => _ContributionLogSheetState();
}

class _ContributionLogSheetState extends State<_ContributionLogSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  static const _quickAmounts = [100, 250, 500, 1000];

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double? get _parsedAmount {
    final cleaned = _amountController.text.replaceAll(',', '').trim();
    final value = double.tryParse(cleaned);
    if (value == null || value <= 0) return null;
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final currency = widget.jar.currency;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.isWithdraw
                    ? 'Withdraw from ${widget.jar.title}'
                    : 'Add Deposit to ${widget.jar.title} ${widget.jar.emoji}',
                style: text.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Current balance: ${SavingsJarMath.formatMoney(widget.jar.currentAmount, currency: currency)}',
                style: text.bodySmall,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _quickAmounts)
                    ActionChip(
                      backgroundColor: palette.surfaceSoft,
                      label: Text(
                        '${widget.isWithdraw ? '-' : '+'}$currency$preset',
                        style: text.labelMedium?.copyWith(
                          color: palette.emphasis,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      onPressed: () {
                        _amountController.text = preset.toString();
                        setState(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount ($currency)',
                  hintText: '250',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                maxLength: SavingsLog.maxNoteLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  hintText: 'Skipped iced coffee today ☕',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _parsedAmount != null
                    ? () => Navigator.of(context).pop((
                        amount: _parsedAmount!,
                        note: _noteController.text.trim(),
                      ))
                    : null,
                icon: Icon(
                  widget.isWithdraw
                      ? Icons.remove_circle_outline_rounded
                      : Icons.savings_rounded,
                ),
                label: Text(
                  widget.isWithdraw ? 'Record Withdrawal' : 'Save Deposit ✨',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
