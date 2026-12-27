import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../domain/community_moderation_models.dart';

/// Shared by the developer's public feed menu and reports inbox.
Future<bool?> confirmModDelete(
  BuildContext context, {
  required CommunityReportTargetType target,
  required String preview,
}) {
  final post = target == CommunityReportTargetType.post;
  final theme = Theme.of(context);
  final p = context.dearlyPalette;
  return showDearlyDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      icon: Icon(Icons.shield_outlined, color: p.emphasis),
      title: Text(post ? 'Remove this post?' : 'Remove this comment?'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.surfaceSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              preview.trim().isEmpty ? 'Photo post' : preview.trim(),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            post
                ? 'This permanently removes the public post, its photo and comments.'
                : 'This permanently removes the public comment.',
          ),
          const SizedBox(height: 6),
          Text(
            'Linked reports will be marked as removed.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Cancel'),
        ),
        CozyPressScale(
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Mod Delete'),
          ),
        ),
      ],
    ),
  );
}
