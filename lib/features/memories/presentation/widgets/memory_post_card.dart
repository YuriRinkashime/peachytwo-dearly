import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/preferences/device_preferences_provider.dart';
import '../../../../core/storage/dearly_media_service.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/reaction_burst.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/photo_preview.dart';
import '../../../../core/widgets/profile_preview_sheet.dart';
import '../../../home/domain/dashboard_models.dart';
import '../../../onboarding/presentation/couple_state_provider.dart';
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
    this.onSendToPartner,
    this.onToggleVisibility,
    this.onDelete,
    this.onReport,
    this.onModDelete,
  });

  final MemoryPost post;
  final MemoryAuthor? author;
  final String? myUserId;
  final List<MemoryComment> comments;
  final List<MemoryReaction> reactions;
  final ValueChanged<String> onToggleReaction;
  final VoidCallback onOpenComments;
  final Future<void> Function(String note)? onSendToPartner;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final VoidCallback? onModDelete;

  String _buildShareText() {
    final dateStr = formatShortDate(post.memoryDate);
    final caption = post.caption.trim();
    final link = post.isPublic
        ? '\nhttps://dearly.app/community/post/${post.id}'
        : '';
    return caption.isNotEmpty
        ? '$caption\n\n— Shared from Peachytwo Dearly ($dateStr) 🍑💕$link'
        : 'A sweet memory from $dateStr on Peachytwo Dearly 🍑💕$link';
  }

  Future<void> _shareExternal() async {
    await SharePlus.instance.share(ShareParams(text: _buildShareText()));
  }

  Future<void> _handleShareTap(BuildContext context) async {
    if (!post.isPublic || onSendToPartner == null) {
      await _shareExternal();
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _CommunityShareSheet(
        post: post,
        shareText: _buildShareText(),
        onShareLink: _shareExternal,
        onSendToPartner: onSendToPartner!,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final isOwner = post.isOwnedBy(myUserId);
    final counts = MemoryFeedLogic.reactionCounts(reactions);
    final myEmoji = MemoryFeedLogic.myReactionEmoji(reactions, myUserId);
    final defaultReactionEmoji = ref.watch(defaultReactionEmojiProvider);
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final authorPreview = author == null
        ? ProfilePreviewData(
            userId: post.authorId,
            nickname: 'Dearly Couple',
            isSelf: isOwner,
          )
        : ProfilePreviewData.fromMemoryAuthor(
            author!,
            myUserId: myUserId,
            myProfile: session?.profile,
            partnerProfile: session?.partnerProfile,
          );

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
              DearlyAvatar(
                avatarUrl: author?.avatarUrl,
                size: 42,
                profilePreview: authorPreview,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    context.selectionFeedback();
                    ProfilePreviewSheet.show(context, data: authorPreview);
                  },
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
              ),
              if ((isOwner && (onDelete != null || onToggleVisibility != null)) ||
                  (post.isPublic && (onReport != null || onModDelete != null)))
                PopupMenuButton<String>(
                  key: ValueKey('post-options-menu-${post.id}'),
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
                    } else if (value == 'report') {
                      onReport?.call();
                    } else if (value == 'mod_delete') {
                      onModDelete?.call();
                    }
                  },
                  itemBuilder: (context) {
                    final errorColor = Theme.of(context).colorScheme.error;
                    return [
                      if (isOwner && onToggleVisibility != null)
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
                      if (isOwner && onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded, size: 18),
                              SizedBox(width: 10),
                              Text('Delete'),
                            ],
                          ),
                        ),
                      if (post.isPublic && onReport != null)
                        PopupMenuItem(
                          key: ValueKey('post-report-action-${post.id}'),
                          value: 'report',
                          child: const Row(
                            children: [
                              Icon(Icons.flag_outlined, size: 18),
                              SizedBox(width: 10),
                              Text('Report'),
                            ],
                          ),
                        ),
                      if (post.isPublic && onModDelete != null)
                        PopupMenuItem(
                          key: ValueKey('post-mod-delete-action-${post.id}'),
                          value: 'mod_delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.gpp_bad_outlined,
                                size: 18,
                                color: errorColor,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Mod Delete',
                                style: TextStyle(
                                  color: errorColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ];
                  },
                ),
            ],
          ),
          if (isOwner || post.isPublic) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (isOwner) _VisibilityPill(isPublic: post.isPublic),
                if (post.isPublic) _CategoryBadgePill(category: post.category),
              ],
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
                        storagePath: post.photoPath,
                        burstEmoji: defaultReactionEmoji,
                        onHeart: () {
                          ref
                              .read(devicePreferencesProvider.notifier)
                              .hapticSelection();
                          if (myEmoji != defaultReactionEmoji) {
                            onToggleReaction(defaultReactionEmoji);
                          }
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
                onPressed: () => _handleShareTap(context),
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

class _CommunityShareSheet extends StatefulWidget {
  const _CommunityShareSheet({
    required this.post,
    required this.shareText,
    required this.onShareLink,
    required this.onSendToPartner,
  });

  final MemoryPost post;
  final String shareText;
  final Future<void> Function() onShareLink;
  final Future<void> Function(String note) onSendToPartner;

  @override
  State<_CommunityShareSheet> createState() => _CommunityShareSheetState();
}

class _CommunityShareSheetState extends State<_CommunityShareSheet> {
  final _noteController = TextEditingController();
  bool _sending = false;
  bool _showNoteComposer = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _sendToPartner() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await widget.onSendToPartner(_noteController.text.trim());
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Couldn’t send to partner chat right now.'),
            ),
          );
      }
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
        padding: EdgeInsets.fromLTRB(22, 4, 22, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Share Community Post', style: text.titleLarge),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.background,
                border: Border.all(color: palette.cardBorder),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CategoryBadgePill(category: widget.post.category),
                  const SizedBox(height: 8),
                  Text(
                    widget.post.caption.trim().isEmpty
                        ? 'Photo post'
                        : widget.post.caption.trim(),
                    style: text.bodyLarge,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: palette.cardBorder),
              ),
              tileColor: palette.surfaceSoft.withValues(alpha: 0.65),
              leading: CircleAvatar(
                backgroundColor: palette.cardSurface,
                child: Icon(Icons.favorite_rounded, color: palette.primaryDeep),
              ),
              title: Text(
                'Send to Partner (Private Chat)',
                style: text.titleMedium,
              ),
              subtitle: const Text('Add a note before you send it.'),
              trailing: Icon(
                _showNoteComposer
                    ? Icons.expand_less_rounded
                    : Icons.chevron_right_rounded,
                color: palette.emphasis,
              ),
              onTap: () =>
                  setState(() => _showNoteComposer = !_showNoteComposer),
            ),
            if (_showNoteComposer) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                enabled: !_sending,
                maxLength: 200,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Add a cute note (optional)…',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _sending ? null : _sendToPartner,
                icon: const Icon(Icons.send_rounded, size: 18),
                label: Text(_sending ? 'Sending…' : 'Send to Private Chat'),
              ),
            ],
            const SizedBox(height: 10),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: palette.cardBorder),
              ),
              tileColor: palette.cardSurface,
              leading: CircleAvatar(
                backgroundColor: palette.surfaceSoft,
                child: Icon(Icons.link_rounded, color: palette.emphasis),
              ),
              title: const Text('Share Post Link'),
              subtitle: const Text('Share externally or copy link'),
              trailing: IconButton(
                tooltip: 'Copy link',
                icon: Icon(
                  Icons.copy_rounded,
                  size: 19,
                  color: palette.emphasis,
                ),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text:
                          'https://dearly.app/community/post/${widget.post.id}',
                    ),
                  );
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Post link copied! 🔗')),
                  );
                },
              ),
              onTap: () async {
                Navigator.of(context).pop();
                await widget.onShareLink();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBadgePill extends StatelessWidget {
  const _CategoryBadgePill({required this.category});
  final CommunityCategory category;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: palette.surfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder, width: 0.9),
      ),
      child: Text(
        category.chipLabel,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: palette.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MemoryPhoto extends StatefulWidget {
  const _MemoryPhoto({
    required this.tag,
    required this.url,
    this.storagePath,
    this.burstEmoji = '❤️',
    required this.onHeart,
  });
  final String tag;
  final String url;
  final String? storagePath;
  final String burstEmoji;
  final VoidCallback onHeart;

  @override
  State<_MemoryPhoto> createState() => _MemoryPhotoState();
}

class _MemoryPhotoState extends State<_MemoryPhoto> {
  final _burst = GlobalKey<ReactionBurstState>();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      PhotoPreview(
        tag: widget.tag,
        url: widget.url,
        storagePath: widget.storagePath,
        radius: 12,
        onDoubleTap: () {
          _burst.currentState?.play();
          widget.onHeart();
        },
      ),
      ReactionBurst(key: _burst, emoji: widget.burstEmoji, size: 80),
    ],
  );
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
