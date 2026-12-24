import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/cozy_motion.dart';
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
    this.partnerBio,
    required this.myStatus,
    required this.partnerStatus,
    required this.onUpdateMyStatus,
    this.onReactToPartnerStatus,
    this.onReplyToPartnerNote,
  });

  final String myName;
  final String partnerName;
  final AvatarPreset myAvatar;
  final AvatarPreset partnerAvatar;
  final String? myAvatarUrl;
  final String? partnerAvatarUrl;
  final String? partnerBio;
  final PartnerStatus? myStatus;
  final PartnerStatus? partnerStatus;
  final Future<void> Function(MoodPreset mood, String? note) onUpdateMyStatus;
  final Future<void> Function(PartnerStatus status, String emoji)?
  onReactToPartnerStatus;
  final Future<void> Function(String replyText, String? quotedNote)?
  onReplyToPartnerNote;

  Future<void> _openMoodPicker(BuildContext context) async {
    context.selectionFeedback();
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) =>
          _MoodPickerSheet(initialStatus: myStatus, onSave: onUpdateMyStatus),
    );
  }

  Future<void> _openPartnerNoteSheet(BuildContext context) async {
    context.selectionFeedback();
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _PartnerNoteSheet(
        partnerName: partnerName,
        partnerAvatar: partnerAvatar,
        partnerAvatarUrl: partnerAvatarUrl,
        partnerBio: partnerBio,
        partnerStatus: partnerStatus,
        onReact: onReactToPartnerStatus,
        onReplyInChat: onReplyToPartnerNote,
      ),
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
                    onTap: () => _openPartnerNoteSheet(context),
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

    final custom =
        status != null && !MoodPreset.isPresetLabel(status!.moodLabel);
    final label = Text(
      status?.moodPill ?? (isSelf ? 'Tap to set ✨' : 'Quiet right now'),
      maxLines: custom ? 3 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: text.labelMedium?.copyWith(
        color: palette.textPrimary,
        fontWeight: FontWeight.w700,
      ),
    );
    return CozyPressScale(
      child: Material(
        color: isSelf ? palette.surfaceSoft : palette.background,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.cardSurface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: custom
                      ? label
                      : FittedBox(fit: BoxFit.scaleDown, child: label),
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
                  if (status!.hasPartnerReaction) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.cardSurface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: palette.cardBorder),
                      ),
                      child: Text(
                        status!.partnerReaction!,
                        style: const TextStyle(fontSize: 13),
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
        if (context.ultraMotion)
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
  late bool _isCustom;
  late String _customEmoji;
  late final TextEditingController _customMoodController;
  late final TextEditingController _noteController;
  String? _customError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialStatus;
    final hasCustomInitial =
        initial != null && !MoodPreset.isPresetLabel(initial.moodLabel);
    _isCustom = hasCustomInitial;
    _selectedMood = hasCustomInitial
        ? MoodPreset.presets.first
        : MoodPreset.presets.firstWhere(
            (m) => m.label == initial?.moodLabel,
            orElse: () => MoodPreset.presets.first,
          );
    _customEmoji = hasCustomInitial
        ? initial.moodEmoji
        : MoodPreset.customEmojiChoices.first;
    _customMoodController = TextEditingController(
      text: hasCustomInitial ? initial.moodLabel : '',
    );
    _noteController = TextEditingController(text: initial?.statusNote ?? '');
  }

  @override
  void dispose() {
    _customMoodController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    MoodPreset moodToSave = _selectedMood;
    if (_isCustom) {
      final err = MoodPreset.validateCustomMood(_customMoodController.text);
      if (err != null) {
        setState(() => _customError = err);
        return;
      }
      moodToSave = MoodPreset(
        emoji: _customEmoji,
        label: _customMoodController.text.trim(),
      );
    }

    setState(() {
      _saving = true;
      _customError = null;
    });
    try {
      await widget.onSave(moodToSave, _noteController.text);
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
    final customCount = _customMoodController.text.length;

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
                        scale: (!_isCustom && _selectedMood == preset)
                            ? 1.035
                            : 1,
                        duration: context.reduceMotion ? Duration.zero : 300.ms,
                        curve: context.motionCurve,
                        child: ChoiceChip(
                          showCheckmark: false,
                          backgroundColor: palette.background,
                          labelStyle: text.labelMedium?.copyWith(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                          label: Text(preset.displayText),
                          selected:
                              !_isCustom && _selectedMood.label == preset.label,
                          onSelected: (_) {
                            context.selectionFeedback();
                            setState(() {
                              _isCustom = false;
                              _selectedMood = preset;
                              _customError = null;
                            });
                          },
                          selectedColor: Color.alphaBlend(
                            palette.selectionGlow,
                            palette.surfaceSoft,
                          ),
                          side: BorderSide(
                            color:
                                !_isCustom &&
                                    _selectedMood.label == preset.label
                                ? palette.primary
                                : palette.cardBorder,
                          ),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ChoiceChip(
                      showCheckmark: false,
                      backgroundColor: palette.background,
                      labelStyle: text.labelMedium?.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      label: const Text('Custom ✏️'),
                      selected: _isCustom,
                      onSelected: (_) {
                        context.selectionFeedback();
                        setState(() {
                          _isCustom = true;
                          _customError = null;
                        });
                      },
                      selectedColor: Color.alphaBlend(
                        palette.selectionGlow,
                        palette.surfaceSoft,
                      ),
                      side: BorderSide(
                        color: _isCustom ? palette.primary : palette.cardBorder,
                      ),
                      shape: const StadiumBorder(),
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
                  curve: context.motionCurve,
                ),
            if (_isCustom) ...[
              const SizedBox(height: 16),
              Text('Choose an emoji', style: text.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final emoji in MoodPreset.customEmojiChoices)
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        context.selectionFeedback();
                        setState(() => _customEmoji = emoji);
                      },
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _customEmoji == emoji
                              ? palette.selectionGlow
                              : palette.surfaceSoft,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _customEmoji == emoji
                                ? palette.primaryDeep
                                : palette.cardBorder,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 19),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _customMoodController,
                maxLength: MoodPreset.maxCustomLabelLength,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() => _customError = null),
                decoration: InputDecoration(
                  labelText: 'Custom mood',
                  hintText: 'e.g. Baking strawberry cookies',
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 12, right: 6),
                    child: Text(
                      _customEmoji,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0),
                  counterText:
                      '$customCount/${MoodPreset.maxCustomLabelLength}',
                  errorText: _customError,
                ),
              ),
            ],
            const SizedBox(height: 16),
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

class _PartnerNoteSheet extends StatefulWidget {
  const _PartnerNoteSheet({
    required this.partnerName,
    required this.partnerAvatar,
    this.partnerAvatarUrl,
    this.partnerBio,
    required this.partnerStatus,
    this.onReact,
    this.onReplyInChat,
  });

  final String partnerName;
  final AvatarPreset partnerAvatar;
  final String? partnerAvatarUrl;
  final String? partnerBio;
  final PartnerStatus? partnerStatus;
  final Future<void> Function(PartnerStatus status, String emoji)? onReact;
  final Future<void> Function(String replyText, String? quotedNote)?
  onReplyInChat;

  @override
  State<_PartnerNoteSheet> createState() => _PartnerNoteSheetState();
}

class _PartnerNoteSheetState extends State<_PartnerNoteSheet> {
  final _replyController = TextEditingController();
  String? _activeReaction;
  bool _sendingReply = false;

  @override
  void initState() {
    super.initState();
    _activeReaction = widget.partnerStatus?.partnerReaction;
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _react(String emoji) async {
    final status = widget.partnerStatus;
    if (status == null || widget.onReact == null) return;
    context.selectionFeedback();
    final previous = _activeReaction;
    setState(() => _activeReaction = previous == emoji ? null : emoji);
    try {
      await widget.onReact!(status, emoji);
    } catch (_) {
      if (mounted) {
        setState(() => _activeReaction = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Couldn’t save reaction right now.')),
        );
      }
    }
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sendingReply || widget.onReplyInChat == null) return;
    context.impactFeedback();
    setState(() => _sendingReply = true);
    try {
      final quoted = widget.partnerStatus?.hasNote == true
          ? widget.partnerStatus!.statusNote!
          : widget.partnerStatus?.moodPill;
      await widget.onReplyInChat!(text, quoted);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _sendingReply = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Couldn’t send reply right now.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final status = widget.partnerStatus;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 4, 24, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                DearlyAvatar(
                  avatarUrl: widget.partnerAvatarUrl,
                  fallbackPreset: widget.partnerAvatar,
                  size: 56,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.partnerName, style: text.titleLarge),
                      if (widget.partnerBio != null &&
                          widget.partnerBio!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.partnerBio!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surfaceSoft.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: palette.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.cardSurface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: palette.cardBorder),
                          ),
                          child: Text(
                            status?.moodPill ?? 'Quiet right now',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelLarge?.copyWith(
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      if (status != null) ...[
                        const SizedBox(width: 10),
                        Text(
                          formatRelativeTime(status.updatedAt),
                          style: text.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ],
                  ),
                  if (status?.hasNote == true) ...[
                    const SizedBox(height: 12),
                    Text(
                      '“${status!.statusNote!}”',
                      style: text.bodyLarge?.copyWith(
                        fontStyle: FontStyle.italic,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (status != null && widget.onReact != null) ...[
              const SizedBox(height: 16),
              Text('React to status', style: text.titleMedium),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.spaceEvenly,
                runSpacing: 8,
                children: [
                  for (final emoji in PartnerStatus.quickNoteReactions)
                    Semantics(
                      selected: _activeReaction == emoji,
                      button: true,
                      child: CozyPressScale(
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _react(emoji),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _activeReaction == emoji
                                  ? palette.selectionGlow
                                  : palette.surfaceSoft,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _activeReaction == emoji
                                    ? palette.primaryDeep
                                    : palette.cardBorder,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 21),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (widget.onReplyInChat != null) ...[
              const SizedBox(height: 18),
              Text('Reply in Chat', style: text.titleMedium),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      enabled: !_sendingReply,
                      maxLength: 300,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Reply to ${widget.partnerName}…',
                      ),
                      onSubmitted: (_) => _sendReply(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _sendingReply ? null : _sendReply,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Icon(
                      Icons.send_rounded,
                      size: 20,
                      semanticLabel: 'Send reply',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
