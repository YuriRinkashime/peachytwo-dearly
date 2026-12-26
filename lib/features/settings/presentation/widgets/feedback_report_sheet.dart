import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/dearly_icons.dart';
import '../../../../core/preferences/device_preferences_provider.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/updater/update_controller.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../onboarding/presentation/couple_state_provider.dart';
import '../../data/feedback_repository.dart';
import '../../domain/feedback_models.dart';

typedef FeedbackSubmitCallback = Future<void> Function({
  required FeedbackCategory category,
  required String subject,
  required String message,
  required String appVersion,
  required String deviceInfo,
});

/// Clean root-navigator sheet for submitting bug reports, feature suggestions,
/// or general feedback directly to the developer inbox.
class FeedbackReportSheet extends ConsumerStatefulWidget {
  const FeedbackReportSheet({
    super.key,
    this.initialCategory = FeedbackCategory.bug,
    this.onSubmit,
  });

  final FeedbackCategory initialCategory;
  final FeedbackSubmitCallback? onSubmit;

  static Future<bool?> show(
    BuildContext context, {
    FeedbackCategory initialCategory = FeedbackCategory.bug,
    FeedbackSubmitCallback? onSubmit,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => FeedbackReportSheet(
        initialCategory: initialCategory,
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  ConsumerState<FeedbackReportSheet> createState() =>
      _FeedbackReportSheetState();
}

class _FeedbackReportSheetState extends ConsumerState<FeedbackReportSheet> {
  late FeedbackCategory _category = widget.initialCategory;
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  String? _subjectError;
  String? _messageError;
  String? _submitError;
  bool _submitting = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  String _buildDeviceInfo(BuildContext context) {
    final activeTheme = ref.read(themeControllerProvider);
    final quality = ref.read(graphicsQualityProvider);
    final size = MediaQuery.sizeOf(context);
    return 'Theme: ${activeTheme.label} · Graphics: ${quality.label} · ${size.width.round()}x${size.height.round()}';
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final subject = _subjectController.text.trim();
    final message = _messageController.text.trim();
    final subjectErr = FeedbackDraftValidator.validateSubject(subject);
    final messageErr = FeedbackDraftValidator.validateMessage(message);

    if (subjectErr != null || messageErr != null) {
      setState(() {
        _subjectError = subjectErr;
        _messageError = messageErr;
        _submitError = null;
      });
      return;
    }

    final version = ref
        .read(appVersionProvider)
        .maybeWhen(data: (v) => 'v$v', orElse: () => 'v$kFallbackVersion');
    final deviceInfo = _buildDeviceInfo(context);

    setState(() {
      _subjectError = null;
      _messageError = null;
      _submitError = null;
      _submitting = true;
    });

    try {
      if (widget.onSubmit != null) {
        await widget.onSubmit!(
          category: _category,
          subject: subject,
          message: message,
          appVersion: version,
          deviceInfo: deviceInfo,
        );
      } else {
        final repo = ref.read(feedbackRepositoryProvider);
        final session = ref.read(coupleSessionProvider).asData?.value;
        final userId =
            session?.profile?.id ?? ref.read(currentUserProvider)?.id;
        if (repo == null || userId == null) {
          throw StateError('Sign in to send feedback right now.');
        }
        await repo.submitFeedback(
          userId: userId,
          coupleId: session?.couple?.id,
          category: _category,
          subject: subject,
          message: message,
          appVersion: version,
          deviceInfo: deviceInfo,
        );
      }

      if (!mounted) return;
      context.impactFeedback();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = e is StateError
            ? e.message
            : 'Couldn’t send your report right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final version = ref
        .watch(appVersionProvider)
        .maybeWhen(data: (v) => 'v$v', orElse: () => 'v$kFallbackVersion');
    final deviceInfo = _buildDeviceInfo(context);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, 4, 22, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const DearlyIconBadge(child: DearlyIcon(DearlyGlyph.letter)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Feedback & Bug Reports', style: text.titleLarge),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Only the Dearly developer can read your report.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cat in FeedbackCategory.values)
                  ChoiceChip(
                    key: ValueKey('feedback-category-${cat.dbValue}'),
                    showCheckmark: false,
                    avatar: _category == cat
                        ? Icon(
                            Icons.check_rounded,
                            color: palette.emphasis,
                            size: 18,
                          )
                        : switch (cat) {
                            FeedbackCategory.bug => Icon(
                              Icons.bug_report_rounded,
                              color: palette.emphasis,
                              size: 18,
                            ),
                            FeedbackCategory.suggestion => const DearlyIcon(
                              DearlyGlyph.star,
                              size: 18,
                            ),
                            FeedbackCategory.feedback => const DearlyIcon(
                              DearlyGlyph.letter,
                              size: 18,
                            ),
                          },
                    label: Text(cat.shortLabel),
                    selected: _category == cat,
                    onSelected: _submitting
                        ? null
                        : (_) {
                            context.selectionFeedback();
                            setState(() => _category = cat);
                          },
                    selectedColor: palette.surfaceSoft,
                    side: BorderSide(
                      color: _category == cat
                          ? palette.primaryDeep
                          : palette.cardBorder,
                    ),
                    shape: const StadiumBorder(),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('feedback-subject-field'),
              controller: _subjectController,
              enabled: !_submitting,
              textInputAction: TextInputAction.next,
              maxLength: FeedbackDraftValidator.maxSubjectLength,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                if (_subjectError != null) {
                  setState(() => _subjectError = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'Subject',
                hintText: 'Short summary…',
                errorText: _subjectError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('feedback-message-field'),
              controller: _messageController,
              enabled: !_submitting,
              maxLength: FeedbackDraftValidator.maxMessageLength,
              minLines: 4,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                if (_messageError != null) {
                  setState(() => _messageError = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'Details',
                hintMaxLines: 3,
                hintText: _category.hint,
                alignLabelWithHint: true,
                errorText: _messageError,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: palette.surfaceSoft.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.cardBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: palette.emphasis,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Included with your report\n$version · $deviceInfo',
                      style: text.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            if (_submitError != null) ...[
              const SizedBox(height: 10),
              Text(
                _submitError!,
                style: text.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('feedback-submit-button'),
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const Icon(Icons.hourglass_top_rounded, size: 18)
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(_submitting ? 'Sending…' : 'Send to Developer'),
            ),
          ],
        ),
      ),
    );
  }
}
