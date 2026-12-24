import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../onboarding/domain/couple_models.dart';
import '../../domain/dashboard_models.dart';

class MoodStatusSection extends StatelessWidget {
  const MoodStatusSection({
    super.key,
    required this.myName,
    required this.partnerName,
    required this.myAvatar,
    required this.partnerAvatar,
    this.myAvatarUrl,
    this.partnerAvatarUrl,
    required this.myStatus,
    required this.partnerStatus,
    required this.onUpdateMyStatus,
  });

  final String myName;
  final String partnerName;
  final AvatarPreset myAvatar;
  final AvatarPreset partnerAvatar;
  final String? myAvatarUrl;
  final String? partnerAvatarUrl;
  final PartnerStatus? myStatus;
  final PartnerStatus? partnerStatus;
  final Future<void> Function(MoodPreset mood, String? note) onUpdateMyStatus;

  Future<void> _openMoodPicker(BuildContext context) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _MoodPickerSheet(initialStatus: myStatus, onSave: onUpdateMyStatus),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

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
                    Text('Us Right Now', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Live mood & little status notes',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => _openMoodPicker(context),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: Text(myStatus == null ? 'Set mood' : 'Update'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _PartnerMoodTile(
                    name: myName,
                    avatar: myAvatar,
                    avatarUrl: myAvatarUrl,
                    status: myStatus,
                    isSelf: true,
                    onTap: () => _openMoodPicker(context),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 26, left: 4, right: 4),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: palette.surfaceSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.cardBorder),
                      ),
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 15,
                        color: palette.primaryDeep,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _PartnerMoodTile(
                    name: partnerName,
                    avatar: partnerAvatar,
                    avatarUrl: partnerAvatarUrl,
                    status: partnerStatus,
                    isSelf: false,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PartnerMoodTile extends StatelessWidget {
  const _PartnerMoodTile({
    required this.name,
    required this.avatar,
    this.avatarUrl,
    required this.status,
    required this.isSelf,
    this.onTap,
  });

  final String name;
  final AvatarPreset avatar;
  final String? avatarUrl;
  final PartnerStatus? status;
  final bool isSelf;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Material(
      color: palette.surfaceSoft.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isSelf
                  ? palette.primary.withValues(alpha: 0.45)
                  : palette.cardBorder,
            ),
          ),
          child: Column(
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                clipBehavior: Clip.none,
                children: [
                  DearlyAvatar(
                    avatarUrl: avatarUrl,
                    fallbackPreset: avatar,
                    size: 48,
                  ),
                  if (status != null)
                    _MoodPulse(key: ValueKey(status!.updatedAt)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall,
              ),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(minHeight: 28),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    status?.moodPill ??
                        (isSelf ? 'Tap to set ✨' : 'Quiet right now'),
                    maxLines: 1,
                    softWrap: false,
                    style: text.labelMedium?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (status != null) ...[
                if (status!.hasNote) ...[
                  const SizedBox(height: 6),
                  Text(
                    '“${status!.statusNote!}”',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: text.bodySmall?.copyWith(
                      color: palette.textPrimary,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                const Spacer(),
                const SizedBox(height: 4),
                Text(
                  formatRelativeTime(status!.updatedAt),
                  style: text.bodySmall?.copyWith(fontSize: 11),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Marks a shared mood. Replay the ripple on updates without implying presence.
class _MoodPulse extends StatelessWidget {
  const _MoodPulse({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (!context.reduceMotion)
          Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.selectionGlow,
                ),
              )
              .animate()
              .scaleXY(
                begin: 1,
                end: 2.3,
                duration: 1100.ms,
                curve: Curves.easeOutCubic,
              )
              .fadeOut(duration: 1100.ms),
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.primaryDeep,
            border: Border.all(color: palette.cardSurface, width: 2),
          ),
        ),
      ],
    );
  }
}

class _MoodPickerSheet extends StatefulWidget {
  const _MoodPickerSheet({required this.initialStatus, required this.onSave});

  final PartnerStatus? initialStatus;
  final Future<void> Function(MoodPreset mood, String? note) onSave;

  @override
  State<_MoodPickerSheet> createState() => _MoodPickerSheetState();
}

class _MoodPickerSheetState extends State<_MoodPickerSheet> {
  late MoodPreset _selectedMood;
  late final TextEditingController _noteController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedMood = MoodPreset.presets.firstWhere(
      (m) => m.label == widget.initialStatus?.moodLabel,
      orElse: () => MoodPreset.presets.first,
    );
    _noteController = TextEditingController(
      text: widget.initialStatus?.statusNote ?? '',
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(_selectedMood, _noteController.text);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Couldn’t update your mood right now. Try again!'),
          ),
        );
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
            Text('How are you feeling?', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Your partner sees this live on their dashboard.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in MoodPreset.presets)
                      AnimatedScale(
                        scale: _selectedMood == preset ? 1.035 : 1,
                        duration: context.reduceMotion ? Duration.zero : 300.ms,
                        curve: Curves.easeOutBack,
                        child: ChoiceChip(
                          showCheckmark: false,
                          backgroundColor: palette.background,
                          labelStyle: text.labelMedium?.copyWith(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                          label: Text(preset.displayText),
                          selected: _selectedMood.label == preset.label,
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedMood = preset);
                          },
                          selectedColor: Color.alphaBlend(
                            palette.selectionGlow,
                            palette.surfaceSoft,
                          ),
                          side: BorderSide(
                            color: _selectedMood.label == preset.label
                                ? palette.primary
                                : palette.cardBorder,
                          ),
                          shape: const StadiumBorder(),
                        ),
                      ),
                  ],
                )
                .animate(
                  autoPlay: !context.reduceMotion,
                  value: context.reduceMotion ? 1 : 0,
                )
                .scaleXY(
                  begin: .91,
                  end: 1,
                  duration: 390.ms,
                  curve: Curves.easeOutBack,
                ),
            const SizedBox(height: 18),
            TextField(
              controller: _noteController,
              maxLength: PartnerStatus.maxNoteLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Short status note (optional)',
                hintText: 'Grabbing iced matcha, call me later…',
                prefixIcon: Icon(Icons.chat_bubble_outline_rounded, size: 18),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.onPrimary,
                      ),
                    )
                  : const Icon(Icons.favorite_rounded, size: 18),
              label: Text(_saving ? 'Sharing…' : 'Share Mood'),
            ),
          ],
        ),
      ),
    );
  }
}
