import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/cozy_motion.dart';
import '../../core/widgets/pastel_card.dart';
import '../home/presentation/dashboard_providers.dart';
import 'community_screen.dart';
import 'domain/memory_models.dart';
import 'presentation/memories_providers.dart';
import 'presentation/widgets/memory_comments_sheet.dart';
import 'presentation/widgets/memory_composer_sheet.dart';
import 'presentation/widgets/memory_post_card.dart';

/// Private couple scrapbook ("Our Memories").
///
/// Strictly displays ONLY `visibility == 'private'` posts belonging to the
/// couple. Public posts live exclusively on [CommunityScreen] (`/community`).
class MemoriesScreen extends ConsumerStatefulWidget {
  const MemoriesScreen({
    super.key,
    this.initialPostId,
    this.highlightCommentId,
  });

  final String? initialPostId;
  final String? highlightCommentId;

  @override
  ConsumerState<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends ConsumerState<MemoriesScreen> {
  String? _handledDeepLinkKey;

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openCommunity() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/community');
    } else {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const CommunityScreen()));
    }
  }

  Future<void> _openComposer() async {
    await MemoryComposerSheet.show(
      context,
      lockedVisibility: MemoryVisibility.private,
      onSubmit:
          ({
            required caption,
            photoFile,
            required visibility,
            required category,
            required memoryDate,
          }) async {
            await ref
                .read(memoriesProvider.notifier)
                .createPost(
                  caption: caption,
                  photoFile: photoFile,
                  visibility: MemoryVisibility.private,
                  category: CommunityCategory.moments,
                  memoryDate: memoryDate,
                );
            _showSnack('Saved to Our Memories 💕');
          },
    );
  }

  Future<void> _confirmDelete(MemoryPost post) async {
    final confirm = await showDearlyDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this memory?'),
        content: const Text(
          'This removes the post, its photo, and comments permanently.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await ref.read(memoriesProvider.notifier).deletePost(post);
      _showSnack('Memory deleted.');
    } catch (_) {
      _showSnack('Couldn’t delete that memory right now.');
    }
  }

  void _maybeHandleDeepLink(List<MemoryPost> privatePosts) {
    final postId = widget.initialPostId;
    if (postId == null || postId.isEmpty) return;
    final key = '$postId:${widget.highlightCommentId ?? ''}';
    if (_handledDeepLinkKey == key) return;
    final match = privatePosts.where((p) => p.id == postId).firstOrNull;
    if (match == null) return;
    _handledDeepLinkKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      MemoryCommentsSheet.show(
        context,
        post: match,
        highlightCommentId: widget.highlightCommentId,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final feedAsync = ref.watch(memoriesProvider);
    final coupleId = ref.watch(activeCoupleIdProvider);
    final myUserId = ref.watch(memoriesCurrentUserIdProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final feed = feedAsync.asData?.value ?? const MemoriesFeedState();
    final privatePosts = MemoryFeedLogic.filterPrivateMemories(
      posts: feed.posts,
      coupleId: coupleId,
    );
    _maybeHandleDeepLink(privatePosts);

    return DearlyBackground(
      ambient: true,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: palette.primaryDeep,
          backgroundColor: palette.cardSurface,
          onRefresh: () => ref.read(memoriesProvider.notifier).refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              context.bottomNavClearance,
            ),
            children: [
              CozyEntrance(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Our Memories', style: text.headlineSmall),
                              const SizedBox(height: 2),
                              Text(
                                'Private scrapbook · Just the two of you',
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: () {
                            context.impactFeedback();
                            _openComposer();
                          },
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 46),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                          icon: const Icon(
                            Icons.add_photo_alternate_rounded,
                            size: 19,
                          ),
                          label: const Text('Add'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    CozyPressScale(
                      child: Material(
                        color: palette.cardSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: palette.cardBorder,
                            width: 1.2,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: _openCommunity,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: palette.surfaceSoft,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    '🌸',
                                    style: TextStyle(fontSize: 18),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Social Community',
                                        style: text.titleSmall,
                                      ),
                                      Text(
                                        'Browse public couple stories, dates & milestones',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: palette.emphasis,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (feedAsync.isLoading && feed.posts.isEmpty)
                PastelCard(
                  child: Column(
                    children: [
                      Icon(
                        Icons.collections_rounded,
                        color: palette.emphasis,
                        size: 36,
                      ),
                      const SizedBox(height: 12),
                      Text('Gathering memories…', style: text.titleMedium),
                    ],
                  ),
                )
              else if (feedAsync.hasError && privatePosts.isEmpty)
                PastelCard(
                  child: Column(
                    children: [
                      Text('Couldn’t load memories', style: text.titleMedium),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.refresh_rounded),
                        onPressed: () => ref.invalidate(memoriesProvider),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              else if (privatePosts.isEmpty)
                CozyEntrance(
                  child: PastelCard(
                    child: Column(
                      children: [
                        const Text('📸', style: TextStyle(fontSize: 38)),
                        const SizedBox(height: 10),
                        Text(
                          'Your private scrapbook is waiting',
                          textAlign: TextAlign.center,
                          style: text.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Capture a photo or tiny story from today — kept strictly private for just the two of you.',
                          textAlign: TextAlign.center,
                          style: text.bodyMedium,
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: _openComposer,
                          icon: const Icon(Icons.add_rounded, size: 20),
                          label: const Text('Add First Memory'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (var i = 0; i < privatePosts.length; i++) ...[
                  if (i > 0) const SizedBox(height: 16),
                  CozyEntrance(
                    key: ValueKey(privatePosts[i].id),
                    delayMs: 38 + i * 28,
                    child: MemoryPostCard(
                      post: privatePosts[i],
                      author: feed.authorsById[privatePosts[i].authorId],
                      myUserId: myUserId,
                      comments: feed.commentsFor(privatePosts[i].id),
                      reactions: feed.reactionsFor(privatePosts[i].id),
                      onToggleReaction: (emoji) async {
                        try {
                          await ref
                              .read(memoriesProvider.notifier)
                              .toggleReaction(
                                postId: privatePosts[i].id,
                                emoji: emoji,
                              );
                        } catch (_) {
                          _showSnack('Couldn’t update reaction right now.');
                        }
                      },
                      onOpenComments: () => MemoryCommentsSheet.show(
                        context,
                        post: privatePosts[i],
                      ),
                      onDelete: privatePosts[i].isOwnedBy(myUserId)
                          ? () => _confirmDelete(privatePosts[i])
                          : null,
                    ),
                  ),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
