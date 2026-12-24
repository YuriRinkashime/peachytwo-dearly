import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/preferences/device_preferences_provider.dart';
import '../../../../core/storage/dearly_media_service.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/photo_preview.dart';
import '../../../home/domain/dashboard_models.dart';
import '../../domain/memory_models.dart';

class MemoryPostCard extends ConsumerWidget {
  const MemoryPostCard({
    super.key,
    required this.post,
    required this.author,
    required this.myUserId,
    required this.comments,
    required this.reactions,
    required this.onToggleReaction,
    required this.onOpenComments,
    this.onToggleVisibility,
    this.onDelete,
  });

  final MemoryPost post;
  final MemoryAuthor? author;
  final String? myUserId;
  final List<MemoryComment> comments;
  final List<MemoryReaction> reactions;
  final ValueChanged<String> onToggleReaction;
  final VoidCallback onOpenComments;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onDelete;

  Future<void> _shareMemory() async {
    final dateStr = formatShortDate(post.memoryDate);
    final caption = post.caption.trim();
    final shareText = caption.isNotEmpty
        ? '$caption\n\n— Shared from Peachytwo Dearly ($dateStr) 🍑💕'
        : 'A sweet memory from $dateStr on Peachytwo Dearly 🍑💕';
    await SharePlus.instance.share(ShareParams(text: shareText));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final isOwner = post.isOwnedBy(myUserId);
    final counts = MemoryFeedLogic.reactionCounts(reactions);
    final myEmoji = MemoryFeedLogic.myReactionEmoji(reactions, myUserId);

    final signedUrlAsync = post.hasPhoto
        ? ref.watch(signedMediaUrlProvider(post.photoPath))
        : const AsyncData<String?>(null);
    final signedUrl = signedUrlAsync.asData?.value;

    return PastelCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DearlyAvatar(avatarUrl: author?.avatarUrl, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author?.displayName ?? 'Dearly Couple',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatShortDate(post.memoryDate)} · ${formatRelativeTime(post.createdAt)}',
                      style: text.bodySmall?.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (isOwner && (onDelete != null || onToggleVisibility != null))
                PopupMenuButton<String>(
                  tooltip: 'Memory options',
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: palette.textSecondary,
                  ),
                  onSelected: (value) {
                    if (value == 'toggle_visibility') {
                      onToggleVisibility?.call();
                    } else if (value == 'delete') {
                      onDelete?.call();
                    }
                  },
                  itemBuilder: (context) => [
                    if (onToggleVisibility != null)
                      PopupMenuItem(
                        value: 'toggle_visibility',
                        child: Row(
                          children: [
                            Icon(
                              post.isPublic
                                  ? Icons.lock_outline_rounded
                                  : Icons.public_rounded,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              post.isPublic
                                  ? 'Make Private (Just Us)'
                                  : 'Share to Community',
                            ),
                          ],
                        ),
                      ),
                    if (onDelete != null)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 18),
                            SizedBox(width: 10),
                            Text('Delete Memory'),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (isOwner) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: _VisibilityPill(isPublic: post.isPublic),
            ),
          ],
          if (post.hasPhoto) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 14),
              decoration: BoxDecoration(
                color: palette.background,
                border: Border.all(color: palette.cardBorder),
                borderRadius: BorderRadius.circular(18),
              ),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: signedUrl != null
                    ? _MemoryPhoto(
                        tag: 'memory-${post.id}',
                        url: signedUrl,
                        onHeart: () {
                          ref
                              .read(devicePreferencesProvider.notifier)
                              .hapticSelection();
                          if (myEmoji != '❤️') onToggleReaction('❤️');
                        },
                      )
                    : Icon(
                        signedUrlAsync.isLoading
                            ? Icons.photo_outlined
                            : Icons.broken_image_outlined,
                        semanticLabel: signedUrlAsync.isLoading
                            ? 'Loading photo'
                            : 'Photo unavailable',
                        size: 32,
                        color: palette.textSecondary,
                      ),
              ),
            ),
          ],
          if (post.caption.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(post.caption, style: text.bodyLarge?.copyWith(height: 1.45)),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final emoji in MemoryPost.reactionEmojis)
                _ReactionChip(
                  emoji: emoji,
                  count: counts[emoji] ?? 0,
                  selected: myEmoji == emoji,
                  onTap: () {
                    ref
                        .read(devicePreferencesProvider.notifier)
                        .hapticSelection();
                    onToggleReaction(emoji);
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: palette.cardBorder),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: onOpenComments,
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(
                  comments.isEmpty
                      ? 'Comment'
                      : '${comments.length} ${comments.length == 1 ? 'Comment' : 'Comments'}',
                ),
              ),
              TextButton.icon(
                onPressed: _shareMemory,
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text('Share'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemoryPhoto extends StatefulWidget {
  const _MemoryPhoto({
    required this.tag,
    required this.url,
    required this.onHeart,
  });
  final String tag;
  final String url;
  final VoidCallback onHeart;

  @override
  State<_MemoryPhoto> createState() => _MemoryPhotoState();
}

class _MemoryPhotoState extends State<_MemoryPhoto>
    with SingleTickerProviderStateMixin {
  AnimationController? _pop;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _pop?.stop();
    } else {
      _pop ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 580),
      );
      if (!_pop!.isAnimating) _pop!.reset();
    }
  }

  @override
  void dispose() {
    _pop?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pop = context.reduceMotion ? null : _pop;
    return Stack(
      fit: StackFit.expand,
      children: [
        PhotoPreview(
          tag: widget.tag,
          url: widget.url,
          radius: 12,
          onDoubleTap: () {
            pop?.forward(from: 0);
            widget.onHeart();
          },
        ),
        if (pop != null)
          IgnorePointer(
            child: Center(
              child: FadeTransition(
                opacity: pop.drive(
                  TweenSequence([
                    TweenSequenceItem(
                      tween: Tween(begin: 0.0, end: 1.0),
                      weight: 15,
                    ),
                    TweenSequenceItem(tween: ConstantTween(1.0), weight: 45),
                    TweenSequenceItem(
                      tween: Tween(begin: 1.0, end: 0.0),
                      weight: 40,
                    ),
                  ]),
                ),
                child: ScaleTransition(
                  scale: pop.drive(
                    CurveTween(
                      curve: const Interval(0, .56, curve: Curves.easeOutBack),
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.favorite_rounded,
                        size: 92,
                        color: context.dearlyPalette.cardSurface,
                      ),
                      Icon(
                        Icons.favorite_rounded,
                        size: 78,
                        color: context.dearlyPalette.primaryDeep,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _VisibilityPill extends StatelessWidget {
  const _VisibilityPill({required this.isPublic});
  final bool isPublic;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: isPublic
            ? palette.accentGlow.withValues(alpha: 0.55)
            : palette.surfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder, width: 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPublic ? Icons.public_rounded : Icons.lock_rounded,
            size: 15,
            color: palette.emphasis,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              isPublic ? 'Public · Community' : 'Private · Just Us',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.emphasis,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({
    required this.emoji,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return CozyPressScale(
      child: Material(
        color: selected
            ? Color.alphaBlend(palette.selectionGlow, palette.surfaceSoft)
            : palette.surfaceSoft.withValues(alpha: 0.6),
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? palette.primaryDeep : palette.cardBorder,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(emoji, style: const TextStyle(fontSize: 15)),
                if (count > 0) ...[
                  const SizedBox(width: 5),
                  Text(
                    '$count',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: selected ? palette.emphasis : palette.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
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
