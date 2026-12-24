import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/dearly_duo.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../../core/widgets/pastel_selector.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../monthsary/presentation/widgets/anniversary_monthsary_helper.dart';
import '../data/couple_repository.dart';
import '../domain/couple_models.dart';
import '../domain/invite_code_validator.dart';
import 'couple_state_provider.dart';
import 'couple_type_picker.dart';
import 'invite_card.dart';
import 'invite_code_field.dart';
import 'pairing_celebration.dart';

class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen> {
  int _tabIndex = 0; // 0 = Create Our Space, 1 = Join Partner
  late CoupleType _coupleType;
  DateTime? _anniversaryDate;
  bool _celebrateMonthsary = false;

  bool _creatingSpace = false;
  bool _joiningSpace = false;
  String? _createError;
  String? _joinError;

  final _codeController = TextEditingController();
  Timer? _expiryTimer;
  CoupleRepository? _subscriptionOwner;

  RealtimeChannel? _coupleChannel;
  String? _subscribedCoupleId;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(onboardingDraftProvider);
    final existingCouple = ref.read(coupleSessionProvider).asData?.value.couple;
    _coupleType = existingCouple?.coupleType ?? draft.coupleType;
    _anniversaryDate = existingCouple?.anniversaryDate ?? draft.anniversaryDate;
    _celebrateMonthsary =
        existingCouple?.celebrateMonthsary ?? draft.celebrateMonthsary;

    _watchInvite(existingCouple);
  }

  void _watchInvite(CoupleSpace? couple) {
    _expiryTimer?.cancel();
    if (couple != null && !couple.isPaired && !couple.isInviteExpired) {
      _expiryTimer = Timer(
        couple.inviteExpiresAt!.difference(DateTime.now()),
        () {
          if (mounted) setState(() {});
        },
      );
    }
    _syncRealtimeSubscription(couple);
  }

  @override
  void dispose() {
    _unsubscribeRealtime();
    _expiryTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _syncRealtimeSubscription(CoupleSpace? couple) {
    final targetId = (couple != null && !couple.isPaired) ? couple.id : null;

    if (targetId == _subscribedCoupleId) return;
    _unsubscribeRealtime();

    if (targetId == null) return;
    final repo = ref.read(coupleRepositoryProvider);
    if (repo == null) return;

    _subscriptionOwner = repo;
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
      _subscriptionOwner?.unsubscribeChannel(channel);
      _subscriptionOwner = null;
    }
  }

  Future<void> _createOrRefreshSpace() async {
    if (_creatingSpace) return;
    HapticFeedback.lightImpact();
    setState(() {
      _creatingSpace = true;
      _createError = null;
    });
    try {
      await ref
          .read(coupleSessionProvider.notifier)
          .createCoupleSpace(
            coupleType: _coupleType,
            anniversaryDate: _anniversaryDate,
            celebrateMonthsary: _anniversaryDate != null && _celebrateMonthsary,
          );
    } catch (error) {
      if (!mounted) return;
      setState(() => _createError = friendlyPairingError(error));
    } finally {
      if (mounted) setState(() => _creatingSpace = false);
    }
  }

  Future<void> _pasteCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || _joiningSpace || _tabIndex != 1) return;
    final code = InviteCodeValidator.normalize(data?.text ?? '');
    final error = InviteCodeValidator.validate(code);
    setState(() => _joinError = error);
    if (error != null) return;
    HapticFeedback.selectionClick();
    _codeController.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }

  Future<void> _joinPartner() async {
    if (_joiningSpace) return;
    FocusScope.of(context).unfocus();

    final code = _codeController.text;
    final validationError = InviteCodeValidator.validate(code);
    if (validationError != null) {
      setState(() => _joinError = validationError);
      return;
    }

    HapticFeedback.lightImpact();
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

    ref.listen(coupleSessionProvider, (previous, next) {
      final before = previous?.asData?.value;
      final after = next.asData?.value;
      _watchInvite(after?.couple);
      if (before?.isPaired == false && after?.isPaired == true) {
        celebratePairing(context);
      }
    });

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pair up'),
        actions: [
          IconButton(
            tooltip: 'Refresh pairing status',
            onPressed: () => ref.read(coupleSessionProvider.notifier).refresh(),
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
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PastelSelector(
                      labels: const ['Create Our Space', 'Join Partner'],
                      selectedIndex: _tabIndex,
                      onChanged: _joiningSpace || _creatingSpace
                          ? null
                          : (i) {
                              if (i == _tabIndex) return;
                              FocusScope.of(context).unfocus();
                              setState(() {
                                _tabIndex = i;
                                _createError = null;
                                _joinError = null;
                              });
                            },
                    ),
                    const SizedBox(height: 18),
                    CozyEntrance(
                      child: PastelCard(
                        padding: const EdgeInsets.all(24),
                        child: ClipRect(
                          child: AnimatedSize(
                            alignment: Alignment.topCenter,
                            duration: context.reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 320),
                            curve: Curves.easeOutCubic,
                            child: AnimatedSwitcher(
                              duration: context.reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 280),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: _slideMode,
                              layoutBuilder: _modeLayout,
                              child: KeyedSubtree(
                                key: ValueKey(_tabIndex),
                                child: _tabIndex == 0
                                    ? _buildCreateTab(couple, palette, text)
                                    : _buildJoinTab(palette, text),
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
          ),
        ),
      ),
    );
  }

  static Widget _slideMode(Widget child, Animation<double> animation) {
    final direction = child.key == const ValueKey(0) ? -1.0 : 1.0;
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: animation.drive(
          Tween(begin: Offset(direction * .12, 0), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  // Only the incoming form sets the target height, even on rapid reversals.
  static Widget _modeLayout(Widget? current, List<Widget> previous) {
    return Stack(
      // The animated bounds clip both forms, including a taller outgoing one.
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        for (final old in previous)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ExcludeFocus(
              child: ExcludeSemantics(child: IgnorePointer(child: old)),
            ),
          ),
        ?current,
      ],
    );
  }

  Widget _buildCreateTab(
    CoupleSpace? couple,
    DearlyPalette palette,
    TextTheme text,
  ) {
    final hasCode = couple?.inviteCode != null;
    if (couple != null &&
        !couple.isInviteExpired &&
        InviteCodeValidator.isValid(couple.inviteCode!)) {
      return InviteCard(couple: couple, key: ValueKey(couple.inviteCode));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Create Our Space',
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          hasCode
              ? 'This invite has expired. Make a fresh one for your partner.'
              : 'Choose your couple style and make a private invite that lasts 24 hours.',
          textAlign: TextAlign.center,
          style: text.bodyMedium,
        ),
        const SizedBox(height: 20),
        CoupleTypePicker(
          value: _coupleType,
          onChanged: (type) => setState(() => _coupleType = type),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _pickAnniversary,
          icon: const Icon(Icons.calendar_today_rounded, size: 18),
          label: Text(
            _anniversaryDate != null
                ? 'Anniversary: ${formatSqlDate(_anniversaryDate!)}'
                : 'Add Anniversary Date (optional)',
          ),
        ),
        if (_anniversaryDate != null) ...[
          const SizedBox(height: 12),
          AnniversaryMonthsaryHelper(
            anniversaryDate: _anniversaryDate!,
            celebrateMonthsary: _celebrateMonthsary,
            onCelebrateMonthsaryChanged: (v) =>
                setState(() => _celebrateMonthsary = v),
          ),
        ],
        if (_createError != null) ...[
          const SizedBox(height: 14),
          _ErrorBox(message: _createError!),
        ],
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
          label: Text(hasCode ? 'Generate Fresh Code' : 'Generate Invite Code'),
        ),
      ],
    );
  }

  Widget _buildJoinTab(DearlyPalette palette, TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: DearlyDuo(symbol: Icons.mark_email_unread_rounded)),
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
        InviteCodeField(
          controller: _codeController,
          enabled: !_joiningSpace,
          onChanged: () {
            if (_joinError != null) setState(() => _joinError = null);
          },
          onSubmitted: _joinPartner,
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: _joiningSpace ? null : _pasteCode,
          icon: const Icon(Icons.content_paste_rounded, size: 17),
          label: const Text('Paste code'),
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
