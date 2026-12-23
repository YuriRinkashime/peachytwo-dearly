import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/couple_repository.dart';
import '../domain/couple_models.dart';
import '../domain/invite_code_validator.dart';
import 'couple_state_provider.dart';

class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  int _tabIndex = 0; // 0 = Create Our Space, 1 = Join Partner
  late CoupleType _coupleType;
  DateTime? _anniversaryDate;

  bool _creatingSpace = false;
  bool _joiningSpace = false;
  String? _createError;
  String? _joinError;

  final List<TextEditingController> _codeControllers = List.generate(
    InviteCodeValidator.codeLength,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _codeFocusNodes = List.generate(
    InviteCodeValidator.codeLength,
    (_) => FocusNode(),
  );

  RealtimeChannel? _coupleChannel;
  String? _subscribedCoupleId;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(onboardingDraftProvider);
    final existingCouple = ref.read(coupleSessionProvider).asData?.value.couple;
    _coupleType = existingCouple?.coupleType ?? draft.coupleType;
    _anniversaryDate = existingCouple?.anniversaryDate ?? draft.anniversaryDate;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncRealtimeSubscription();
    });
  }

  @override
  void dispose() {
    _unsubscribeRealtime();
    for (final c in _codeControllers) {
      c.dispose();
    }
    for (final f in _codeFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _syncRealtimeSubscription() {
    final couple = ref.read(coupleSessionProvider).asData?.value.couple;
    final targetId = (couple != null && !couple.isPaired) ? couple.id : null;

    if (targetId == _subscribedCoupleId) return;
    _unsubscribeRealtime();

    if (targetId == null) return;
    final repo = ref.read(coupleRepositoryProvider);
    if (repo == null) return;

    _subscribedCoupleId = targetId;
    _coupleChannel = repo.subscribeToCouple(
      coupleId: targetId,
      onUpdated: (updated) {
        if (!mounted) return;
        ref
            .read(coupleSessionProvider.notifier)
            .handleRealtimeCoupleUpdate(updated);
      },
    );
  }

  void _unsubscribeRealtime() {
    final channel = _coupleChannel;
    _coupleChannel = null;
    _subscribedCoupleId = null;
    if (channel != null) {
      ref.read(coupleRepositoryProvider)?.unsubscribeChannel(channel);
    }
  }

  Future<void> _createOrRefreshSpace() async {
    if (_creatingSpace) return;
    setState(() {
      _creatingSpace = true;
      _createError = null;
    });
    try {
      await ref.read(coupleSessionProvider.notifier).createCoupleSpace(
            coupleType: _coupleType,
            anniversaryDate: _anniversaryDate,
          );
      if (!mounted) return;
      _syncRealtimeSubscription();
    } catch (error) {
      if (!mounted) return;
      setState(() => _createError = friendlyPairingError(error));
    } finally {
      if (mounted) setState(() => _creatingSpace = false);
    }
  }

  Future<void> _copyInviteCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Invite code $code copied! Share it with your partner.')),
      );
  }

  String get _enteredCode =>
      _codeControllers.map((c) => c.text.trim()).join().toUpperCase();

  void _onBoxChanged(int index, String value) {
    final cleaned = InviteCodeValidator.normalize(value);
    if (cleaned.length > 1) {
      // Handle full code paste into any box.
      for (var i = 0; i < InviteCodeValidator.codeLength; i++) {
        _codeControllers[i].text = i < cleaned.length ? cleaned[i] : '';
      }
      final nextFocus = cleaned.length < InviteCodeValidator.codeLength
          ? cleaned.length
          : InviteCodeValidator.codeLength - 1;
      _codeFocusNodes[nextFocus].requestFocus();
      setState(() => _joinError = null);
      return;
    }

    if (cleaned.isNotEmpty) {
      _codeControllers[index].text = cleaned;
      _codeControllers[index].selection = const TextSelection.collapsed(
        offset: 1,
      );
      if (index < InviteCodeValidator.codeLength - 1) {
        _codeFocusNodes[index + 1].requestFocus();
      } else {
        _codeFocusNodes[index].unfocus();
      }
    } else if (index > 0) {
      _codeFocusNodes[index - 1].requestFocus();
    }
    setState(() => _joinError = null);
  }

  Future<void> _joinPartner() async {
    if (_joiningSpace) return;
    FocusScope.of(context).unfocus();

    final code = _enteredCode;
    final validationError = InviteCodeValidator.validate(code);
    if (validationError != null) {
      setState(() => _joinError = validationError);
      return;
    }

    setState(() {
      _joiningSpace = true;
      _joinError = null;
    });
    try {
      await ref.read(coupleSessionProvider.notifier).pairWithInviteCode(code);
    } catch (error) {
      if (!mounted) return;
      setState(() => _joinError = friendlyPairingError(error));
    } finally {
      if (mounted) setState(() => _joiningSpace = false);
    }
  }

  Future<void> _pickAnniversary() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _anniversaryDate ?? now,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year + 5, 12, 31),
      helpText: 'Select your anniversary date',
    );
    if (picked != null && mounted) {
      setState(() => _anniversaryDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final couple = session?.couple;

    // Ensure Realtime subscription stays synced with the latest unpaired couple.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncRealtimeSubscription();
    });

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pair With Your Partner'),
        actions: [
          IconButton(
            tooltip: 'Refresh pairing status',
            onPressed: () =>
                ref.read(coupleSessionProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Sign Out',
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: DearlyBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PairingTabs(
                      selectedIndex: _tabIndex,
                      onChanged: (i) => setState(() {
                        _tabIndex = i;
                        _createError = null;
                        _joinError = null;
                      }),
                    ),
                    const SizedBox(height: 18),
                    PastelCard(
                      padding: const EdgeInsets.all(24),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _tabIndex == 0
                            ? KeyedSubtree(
                                key: const ValueKey('create'),
                                child: _buildCreateTab(couple, palette, text),
                              )
                            : KeyedSubtree(
                                key: const ValueKey('join'),
                                child: _buildJoinTab(palette, text),
                              ),
                      ),
                    )
                        .animate()
                        .fadeIn(duration: 360.ms, curve: Curves.easeOutCubic)
                        .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCreateTab(
    CoupleSpace? couple,
    DearlyPalette palette,
    TextTheme text,
  ) {
    final hasCode = couple != null &&
        couple.inviteCode != null &&
        couple.inviteCode!.length == InviteCodeValidator.codeLength;
    final expired = couple?.isInviteExpired ?? true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.surfaceSoft, palette.accentGlow],
              ),
              shape: BoxShape.circle,
              border: Border.all(color: palette.cardBorder, width: 1.5),
            ),
            child: Icon(
              Icons.favorite_rounded,
              size: 32,
              color: palette.primaryDeep,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          hasCode ? 'Your Private Invite Code' : 'Create Our Space',
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          hasCode
              ? 'Send this 6-character code to your partner. This screen will open your shared home automatically as soon as they join!'
              : 'Create a private 1-partner space and get a 6-character code valid for 24 hours.',
          textAlign: TextAlign.center,
          style: text.bodyMedium,
        ),
        const SizedBox(height: 20),
        if (!hasCode || expired) ...[
          Text('Couple style', style: text.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final type in CoupleType.values)
                ChoiceChip(
                  label: Text('${type.emoji} ${type.label}'),
                  selected: _coupleType == type,
                  onSelected: (_) => setState(() => _coupleType = type),
                  selectedColor: palette.surfaceSoft,
                  side: BorderSide(
                    color: _coupleType == type
                        ? palette.primary
                        : palette.cardBorder,
                  ),
                  shape: const StadiumBorder(),
                ),
            ],
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _pickAnniversary,
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(
              _anniversaryDate != null
                  ? 'Anniversary: ${formatSqlDate(_anniversaryDate!)}'
                  : 'Add Anniversary Date (optional)',
            ),
          ),
          const SizedBox(height: 18),
        ],
        if (hasCode) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: palette.surfaceSoft,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.cardBorder, width: 1.5),
            ),
            child: Column(
              children: [
                Text(
                  couple.inviteCode!.split('').join('  '),
                  style: text.headlineMedium?.copyWith(
                    fontSize: 32,
                    letterSpacing: 4,
                    color: expired
                        ? palette.textSecondary
                        : palette.primaryDeep,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  expired
                      ? 'This invite code has expired.'
                      : 'Expires in 24 hours • Strictly 1 partner only',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (!expired) ...[
            FilledButton.icon(
              onPressed: () => _copyInviteCode(couple.inviteCode!),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy Invite Code'),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.primaryDeep,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Waiting for your partner to join…',
                  style: text.bodySmall?.copyWith(
                    color: palette.primaryDeep,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ],
        if (_createError != null) ...[
          const SizedBox(height: 14),
          _ErrorBox(message: _createError!),
        ],
        if (!hasCode || expired) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _creatingSpace ? null : _createOrRefreshSpace,
            icon: _creatingSpace
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: palette.onPrimary,
                    ),
                  )
                : const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(
              expired && hasCode
                  ? 'Generate Fresh Code'
                  : 'Generate Invite Code',
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildJoinTab(DearlyPalette palette, TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: palette.surfaceSoft,
              shape: BoxShape.circle,
              border: Border.all(color: palette.cardBorder, width: 1.5),
            ),
            child: Icon(
              Icons.link_rounded,
              size: 32,
              color: palette.primaryDeep,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Join Your Partner',
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Enter the 6-character invite code your partner shared with you.',
          textAlign: TextAlign.center,
          style: text.bodyMedium,
        ),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < InviteCodeValidator.codeLength; i++)
              SizedBox(
                width: 48,
                child: TextField(
                  controller: _codeControllers[i],
                  focusNode: _codeFocusNodes[i],
                  enabled: !_joiningSpace,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.characters,
                  style: text.headlineSmall?.copyWith(
                    color: palette.primaryDeep,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: palette.cardBorder),
                    ),
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\s-]')),
                  ],
                  onChanged: (value) => _onBoxChanged(i, value),
                  onSubmitted: (_) {
                    if (i == InviteCodeValidator.codeLength - 1) {
                      _joinPartner();
                    }
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Tip: You can paste all 6 characters into the first box.',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        if (_joinError != null) ...[
          const SizedBox(height: 14),
          _ErrorBox(message: _joinError!),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _joiningSpace ? null : _joinPartner,
          child: _joiningSpace
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: palette.onPrimary,
                  ),
                )
              : const Text('Pair With Partner'),
        ),
      ],
    );
  }
}

class _PairingTabs extends StatelessWidget {
  const _PairingTabs({
    required this.selectedIndex,
    required this.onChanged,
  });

  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: palette.surfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabPill(
              label: 'Create Our Space',
              selected: selectedIndex == 0,
              onTap: () => onChanged(0),
            ),
          ),
          Expanded(
            child: _TabPill(
              label: 'Join Partner',
              selected: selectedIndex == 1,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: selected ? palette.cardSurface : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: palette.primary.withValues(alpha: 0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: selected ? palette.primaryDeep : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: errorColor.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: errorColor.withValues(alpha: 0.32)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, size: 20, color: errorColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
