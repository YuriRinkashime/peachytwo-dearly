import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../data/unlink_repository.dart';
import '../domain/unlink_models.dart';
import 'unlink_providers.dart';

class UnlinkCoupleScreen extends ConsumerStatefulWidget {
  const UnlinkCoupleScreen({super.key});

  @override
  ConsumerState<UnlinkCoupleScreen> createState() => _UnlinkCoupleScreenState();
}

class _UnlinkCoupleScreenState extends ConsumerState<UnlinkCoupleScreen> {
  final _messageController = TextEditingController();
  UnlinkReason _selectedReason = UnlinkReason.separateWays;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submitRequest() async {
    final confirmed = await showDearlyDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send a gentle unlink request?'),
        content: const Text(
          'Your partner will see your reason and any note you add. You can withdraw the request until it’s confirmed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not right now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Send Request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    ref.read(devicePreferencesProvider.notifier).hapticLight();
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(pendingUnlinkProvider.notifier)
          .requestUnlink(
            reason: _selectedReason,
            closingMessage: _messageController.text.trim(),
          );
      if (!mounted) return;
      _messageController.clear();
      setState(() => _submitting = false);
      _showSnack('Your gentle check-in has been shared with your partner.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = friendlyUnlinkError(e);
      });
    }
  }

  Future<void> _cancelRequest(
    UnlinkRequest request, {
    required bool isMine,
  }) async {
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(pendingUnlinkProvider.notifier).cancelUnlink(request.id);
      if (!mounted) return;
      setState(() => _submitting = false);
      _showSnack(
        isMine
            ? 'Request withdrawn. Your shared space stays open.'
            : 'Paused gently. Your shared space stays open.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = friendlyUnlinkError(e);
      });
    }
  }

  Future<void> _confirmUnlink(UnlinkRequest request) async {
    final confirmed = await showDearlyDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Close this chapter gently?'),
        content: const Text(
          'This permanently deletes your shared notes, lists, and games for both of you. You each keep your own account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep Space Open'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm & Close Gently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    ref.read(devicePreferencesProvider.notifier).hapticLight();
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref.read(pendingUnlinkProvider.notifier).confirmUnlink(request.id);
      if (!mounted) return;
      setState(() => _submitting = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = friendlyUnlinkError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final pendingAsync = ref.watch(pendingUnlinkProvider);
    final pending = pendingAsync.asData?.value;

    final myId = session?.profile?.id;
    final partnerName = (session?.partnerProfile?.nickname?.isNotEmpty ?? false)
        ? session!.partnerProfile!.nickname!
        : 'Your partner';

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Close This Chapter'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/settings'),
        ),
      ),
      body: DearlyBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            children: [
              PastelCard(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: palette.surfaceSoft,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            '🕊️',
                            style: TextStyle(fontSize: 22),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Mutual & respectful unlinking',
                            style: text.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'You both keep your accounts. Closing the space permanently removes shared notes, lists, and games.',
                      style: text.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.primary),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: text.bodySmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (pendingAsync.isLoading)
                const Center(child: CircularProgressIndicator())
              else if (pendingAsync.hasError)
                OutlinedButton.icon(
                  onPressed: () =>
                      ref.read(pendingUnlinkProvider.notifier).refresh(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry loading request'),
                )
              else if (pending == null)
                _buildRequestForm(palette, text, partnerName)
              else if (pending.isRequestedBy(myId))
                _buildRequesterPendingCard(palette, text, pending, partnerName)
              else
                _buildPartnerResponseCard(palette, text, pending, partnerName),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRequestForm(
    DearlyPalette palette,
    TextTheme text,
    String partnerName,
  ) {
    return PastelCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What feels closest right now?', style: text.titleLarge),
          const SizedBox(height: 4),
          Text(
            '$partnerName will see your choice. You don’t have to explain.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 14),
          for (final reason in UnlinkReason.values) ...[
            CozyPressScale(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  ref
                      .read(devicePreferencesProvider.notifier)
                      .hapticSelection();
                  setState(() => _selectedReason = reason);
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _selectedReason == reason
                        ? palette.surfaceSoft
                        : palette.background,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _selectedReason == reason
                          ? palette.primary
                          : palette.cardBorder,
                      width: _selectedReason == reason ? 2 : 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(reason.emoji, style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(reason.label, style: text.titleSmall),
                            const SizedBox(height: 2),
                            Text(reason.subtitle, style: text.bodySmall),
                          ],
                        ),
                      ),
                      if (_selectedReason == reason)
                        Icon(
                          Icons.check_circle_rounded,
                          color: palette.primaryDeep,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 6),
          TextField(
            controller: _messageController,
            maxLength: 240,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Closing note (optional)',
              hintText: 'Share a few kind words or leave blank…',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Your partner can confirm right away. If they don’t respond, you can close the space after seven days.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.surfaceSoft,
              foregroundColor: palette.textPrimary,
            ),
            onPressed: _submitting ? null : _submitRequest,
            child: _submitting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: palette.primaryDeep,
                    ),
                  )
                : const Text('Send Gentle Unlink Request'),
          ),
        ],
      ),
    );
  }

  Widget _buildRequesterPendingCard(
    DearlyPalette palette,
    TextTheme text,
    UnlinkRequest request,
    String partnerName,
  ) {
    final soloUnlocked = request.isSoloSafetyUnlocked();
    final daysLeft = request.daysRemainingForSolo();

    return PastelCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Waiting on $partnerName', style: text.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Your request has been sent. You can withdraw it while you wait.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 14),
          _ReasonSummaryBox(request: request),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surfaceSoft.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.cardBorder),
            ),
            child: Text(
              soloUnlocked
                  ? '7 days have passed since your request. If $partnerName hasn’t been able to respond, you can now close this space gently on your own.'
                  : 'If $partnerName hasn’t responded, you can close the space yourself in $daysLeft ${daysLeft == 1 ? 'day' : 'days'}.',
              style: text.bodySmall,
            ),
          ),
          const SizedBox(height: 18),
          if (soloUnlocked) ...[
            FilledButton(
              onPressed: _submitting ? null : () => _confirmUnlink(request),
              child: const Text('Confirm & Close Gently'),
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton(
            onPressed: _submitting
                ? null
                : () => _cancelRequest(request, isMine: true),
            child: const Text('Withdraw Request'),
          ),
        ],
      ),
    );
  }

  Widget _buildPartnerResponseCard(
    DearlyPalette palette,
    TextTheme text,
    UnlinkRequest request,
    String partnerName,
  ) {
    return PastelCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$partnerName asked to close this chapter',
            style: text.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'You can cancel this request and keep your space open. After seven days, $partnerName can close it without a reply.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 14),
          _ReasonSummaryBox(request: request),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _submitting
                ? null
                : () => _cancelRequest(request, isMine: false),
            child: const Text('Pause & Talk First'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _submitting ? null : () => _confirmUnlink(request),
            child: const Text('Confirm & Close Gently'),
          ),
        ],
      ),
    );
  }
}

class _ReasonSummaryBox extends StatelessWidget {
  const _ReasonSummaryBox({required this.request});

  final UnlinkRequest request;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(request.reason.emoji, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(request.reason.label, style: text.titleSmall),
              ),
            ],
          ),
          if (request.closingMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              '“${request.closingMessage!}”',
              style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
            ),
          ],
        ],
      ),
    );
  }
}
