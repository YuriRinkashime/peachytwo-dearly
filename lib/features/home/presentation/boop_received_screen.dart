import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_models.dart';
import '../../../core/notifications/notification_providers.dart';
import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/dearly_avatar.dart';
import '../../../core/widgets/dearly_duo.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../chat/presentation/chat_screen.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../domain/dashboard_models.dart';

/// Dedicated `/boop` destination opened when tapping a partner Boop
/// notification (from Android tray or Notification Inbox).
class BoopReceivedScreen extends ConsumerStatefulWidget {
  const BoopReceivedScreen({
    super.key,
    this.senderName,
    this.message,
    this.sentAtIso,
  });

  final String? senderName;
  final String? message;
  final String? sentAtIso;

  @override
  ConsumerState<BoopReceivedScreen> createState() => _BoopReceivedScreenState();
}

class _BoopReceivedScreenState extends ConsumerState<BoopReceivedScreen> {
  bool _sending = false;

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _boopBack(String partnerName) async {
    if (_sending) return;
    final remaining = ref.read(boopCooldownProvider);
    if (remaining > 0) {
      _showSnack(
        'You already booped $partnerName! Try again in ${BoopCooldownMath.formatRemaining(remaining)} 💕',
      );
      return;
    }
    if (ref.read(devicePreferencesProvider).hapticsEnabled) {
      context.impactFeedback(strong: true);
    }
    setState(() => _sending = true);
    try {
      final result = await ref
          .read(coupleNotificationsProvider.notifier)
          .sendBoop(message: 'Booping you right back! 🍑💕');
      if (!mounted) return;
      if (result == null) {
        _showSnack('Boop is unavailable right now.');
        return;
      }
      if (!result.sent) {
        _showSnack(
          'You can boop $partnerName again in ${BoopCooldownMath.formatRemaining(result.retryAfterSeconds)} 💕',
        );
        return;
      }
      _showSnack('Booped $partnerName back! 🍑💕');
    } catch (_) {
      _showSnack('Couldn’t send boop right now.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _openChat() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/chat');
    } else {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const CoupleChatScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final partner = session?.partnerProfile;
    final cooldown = ref.watch(boopCooldownProvider);

    final resolvedPartner =
        (widget.senderName != null && widget.senderName!.trim().isNotEmpty)
        ? widget.senderName!.trim()
        : ((partner?.nickname?.isNotEmpty ?? false)
              ? partner!.nickname!
              : 'Your partner');

    final resolvedMessage =
        (widget.message != null && widget.message!.trim().isNotEmpty)
        ? widget.message!.trim()
        : 'Sending a tiny tap to say I’m thinking of you right now 💕';

    final sentAt = widget.sentAtIso != null
        ? DateTime.tryParse(widget.sentAtIso!)?.toUtc()
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Boop!'),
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
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: PastelCard(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: _BoopGreeting()),
                      const SizedBox(height: 18),
                      if (partner != null) ...[
                        Center(
                          child: DearlyAvatar(
                            avatarUrl: partner.avatarUrl,
                            size: 46,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text(
                        '$resolvedPartner has booped you!',
                        style: text.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      if (sentAt != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          formatRelativeTime(sentAt),
                          style: text.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: palette.surfaceSoft.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Text(
                          '“$resolvedMessage”',
                          style: text.bodyLarge?.copyWith(
                            fontStyle: FontStyle.italic,
                            height: 1.45,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 24),
                      CozyPressScale(
                        enabled: !_sending && cooldown == 0,
                        child: FilledButton.icon(
                          onPressed: (_sending || cooldown > 0)
                              ? null
                              : () => _boopBack(resolvedPartner),
                          icon: const Text(
                            '🍑',
                            style: TextStyle(fontSize: 18),
                          ),
                          label: Text(
                            _sending
                                ? 'Sending boop…'
                                : cooldown > 0
                                ? 'Booped · ${BoopCooldownMath.formatRemaining(cooldown)}'
                                : 'Boop Back',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _openChat,
                        icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                        label: const Text('Reply in Chat'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoopGreeting extends StatelessWidget {
  const _BoopGreeting();

  @override
  Widget build(BuildContext context) {
    const Widget duo = DearlyDuo(width: 148, animate: false);
    if (!context.ultraMotion) return duo;
    return ExcludeSemantics(
      child: SizedBox(
        width: 232,
        height: 166,
        child: Stack(
          alignment: Alignment.center,
          children: [
            duo
                .animate()
                .moveY(
                  begin: 12,
                  end: -8,
                  duration: 360.ms,
                  curve: const DearlySpring(),
                )
                .then()
                .moveY(
                  begin: 0,
                  end: 8,
                  duration: 520.ms,
                  curve: const DearlySpring(),
                ),
            for (var i = 0; i < 6; i++)
              Align(
                alignment: Alignment(i.isEven ? -.9 : .9, .58),
                child:
                    (i % 3 == 0
                            ? const Text('🍑', style: TextStyle(fontSize: 21))
                            : Icon(
                                Icons.favorite_rounded,
                                size: i.isOdd ? 19 : 14,
                                color: context.dearlyPalette.primaryDeep,
                              ))
                        .animate(delay: (i * 155).ms)
                        .fadeIn(duration: 160.ms)
                        .move(
                          begin: Offset.zero,
                          end: Offset(i.isEven ? 16 : -16, -111),
                          duration: 1200.ms,
                          curve: Curves.easeOutQuad,
                        )
                        .fadeOut(delay: 820.ms, duration: 380.ms),
              ),
          ],
        ),
      ),
    );
  }
}
