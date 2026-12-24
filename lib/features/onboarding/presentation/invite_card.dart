import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/theme/strawberry_milk_theme.dart';
import '../domain/couple_models.dart';

class InviteCard extends StatefulWidget {
  const InviteCard({super.key, required this.couple});

  final CoupleSpace couple;

  @override
  State<InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends State<InviteCard> {
  final _cardKey = GlobalKey();
  bool _sharing = false;

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _copy() async {
    if (widget.couple.isInviteExpired) return;
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: widget.couple.inviteCode!));
    if (mounted) _message('Invite code copied');
  }

  Future<void> _share() async {
    if (_sharing || widget.couple.isInviteExpired) return;
    final code = widget.couple.inviteCode!;
    HapticFeedback.lightImpact();
    setState(() => _sharing = true);
    try {
      final boundary =
          _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image
          .toByteData(format: ui.ImageByteFormat.png)
          .whenComplete(image.dispose);
      if (!mounted ||
          widget.couple.inviteCode != code ||
          widget.couple.isInviteExpired) {
        return;
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes!.buffer.asUint8List(), mimeType: 'image/png'),
          ],
          fileNameOverrides: ['dearly-invite.png'],
          text: 'Join me in Peachytwo Dearly with code $code',
        ),
      );
    } catch (_) {
      if (mounted) {
        _message('Couldn’t share the card. Try copying the code instead.');
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final code = widget.couple.inviteCode!;
    final expires = widget.couple.inviteExpiresAt!.toLocal();
    final dates = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          key: _cardKey,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
            decoration: BoxDecoration(
              color: p.surfaceSoft,
              gradient: !context.dearlyGraphicsQuality.enableShadows
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        p.surfaceSoft,
                        Color.lerp(p.surfaceSoft, p.accentGlow, .65)!,
                      ],
                    ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.cardBorder, width: 1.2),
            ),
            child: Column(
              children: [
                Icon(Icons.favorite_rounded, color: p.primaryDeep, size: 24),
                const SizedBox(height: 4),
                Text(
                  'Peachytwo Dearly',
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                // Six ASCII characters fit version 1. Leave four clear modules
                // on every side, including when sharing from the dark theme.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: QrImageView(
                      data: code,
                      size: 174,
                      version: 1,
                      errorCorrectionLevel: QrErrorCorrectLevel.Q,
                      padding: const EdgeInsets.all(24),
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: StrawberryMilkColors.warmCocoa,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: StrawberryMilkColors.warmCocoa,
                      ),
                      semanticsLabel: 'Scan for invite code $code',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    code,
                    style: text.headlineMedium?.copyWith(letterSpacing: 5),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enter this code in Join Partner',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: p.textPrimary),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Expires ${dates.formatMediumDate(expires)} at ${dates.formatTimeOfDay(TimeOfDay.fromDateTime(expires))}',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _sharing ? null : _share,
          icon: const Icon(Icons.share_rounded, size: 19),
          label: const Text('Share Invite Card'),
        ),
        TextButton.icon(
          onPressed: _copy,
          icon: const Icon(Icons.copy_rounded, size: 17),
          label: const Text('Copy Invite Code'),
        ),
        const SizedBox(height: 6),
        Text(
          'Your shared home will open when your partner joins.',
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
      ],
    );
  }
}
