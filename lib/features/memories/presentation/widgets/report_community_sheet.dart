import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../domain/community_moderation_models.dart';

/// Root modal sheet for reporting a public Community post or comment.
class ReportCommunitySheet extends StatefulWidget {
  const ReportCommunitySheet({
    super.key,
    required this.targetType,
    required this.previewText,
    required this.onSubmit,
  });

  final CommunityReportTargetType targetType;
  final String previewText;
  final Future<void> Function(CommunityReportReason reason, String details)
  onSubmit;

  static Future<bool?> show(
    BuildContext context, {
    required CommunityReportTargetType targetType,
    required String previewText,
    required Future<void> Function(CommunityReportReason reason, String details)
    onSubmit,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => ReportCommunitySheet(
        targetType: targetType,
        previewText: previewText,
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  State<ReportCommunitySheet> createState() => _ReportCommunitySheetState();
}

class _ReportCommunitySheetState extends State<ReportCommunitySheet> {
  CommunityReportReason? _selectedReason;
  final _detailsController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final validationError = CommunityReportValidator.validateDetails(
      _detailsController.text,
      reason: _selectedReason,
    );
    if (validationError != null) {
      setState(() => _error = validationError);
      return;
    }

    context.impactFeedback();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_selectedReason!, _detailsController.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Couldn’t send your report right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final cleanPreview = widget.previewText.trim();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.targetType == CommunityReportTargetType.comment
                          ? 'Report Comment'
                          : 'Report Community Post',
                      style: text.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Only the developer can review your report. They’ll see your name, avatar and the reported content.',
                      style: text.bodySmall,
                    ),
                    if (cleanPreview.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.surfaceSoft,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Text(
                          cleanPreview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text('Why are you reporting this?', style: text.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final reason in CommunityReportReason.values)
                          ChoiceChip(
                            key: ValueKey('report-reason-${reason.dbValue}'),
                            showCheckmark: false,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            labelStyle: text.labelLarge?.copyWith(
                              color: palette.textPrimary,
                              fontWeight: _selectedReason == reason
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                            label: Text(
                              _selectedReason == reason
                                  ? '✓ ${reason.label}'
                                  : '${reason.emoji} ${reason.label}',
                            ),
                            selected: _selectedReason == reason,
                            onSelected: _submitting
                                ? null
                                : (_) {
                                    context.selectionFeedback();
                                    setState(() {
                                      _selectedReason = reason;
                                      _error = null;
                                    });
                                  },
                            selectedColor: Color.alphaBlend(
                              palette.selectionGlow,
                              palette.surfaceSoft,
                            ),
                            side: BorderSide(
                              color: _selectedReason == reason
                                  ? palette.primaryDeep
                                  : palette.cardBorder,
                            ),
                            shape: const StadiumBorder(),
                          ),
                      ],
                    ),
                    if (_selectedReason != null) ...[
                      const SizedBox(height: 6),
                      Text(_selectedReason!.description, style: text.bodySmall),
                    ],
                    const SizedBox(height: 14),
                    TextField(
                      key: const ValueKey('report-details-field'),
                      controller: _detailsController,
                      enabled: !_submitting,
                      maxLength: CommunityReportValidator.maxDetailsLength,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Optional note',
                        hintText: 'What should the moderator know?',
                      ),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _error!,
                        style: text.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: CozyPressScale(
                enabled: !_submitting,
                child: FilledButton.icon(
                  key: const ValueKey('report-submit-btn'),
                  onPressed: _submitting ? null : _submit,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(_submitting ? 'Submitting…' : 'Submit Report'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
