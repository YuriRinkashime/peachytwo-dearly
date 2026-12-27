import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'presentation/widgets/mod_delete_dialog.dart';

import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/cozy_motion.dart';
import '../../core/widgets/pastel_card.dart';
import '../../core/widgets/pastel_selector.dart';
import '../chat/presentation/chat_providers.dart';
import '../settings/presentation/feedback_providers.dart';
import 'domain/community_moderation_models.dart';
import 'domain/memory_models.dart';
import 'presentation/memories_providers.dart';
import 'presentation/widgets/memory_comments_sheet.dart';
import 'presentation/widgets/memory_composer_sheet.dart';
import 'presentation/widgets/memory_post_card.dart';
import 'presentation/widgets/report_community_sheet.dart';

/// Dedicated Social Community feed (`/community`).
///
/// Shows ONLY `visibility == 'public'` posts with category & sort filters,
/// live Supabase Realtime auto-refresh, emoji reactions, threaded comments,
/// and direct Share-to-Partner-Chat cards.
class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({
    super.key,
    this.initialPostId,
    this.highlightCommentId,
  });

  final String? initialPostId;
  final String? highlightCommentId;

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  CommunityCategory? _selectedCategory; // null = All
  CommunitySort _sort = CommunitySort.latest;
  String? _handledDeepLinkKey;

  void _showSnack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _openComposer() async {
    await MemoryComposerSheet.show(
      context,
      lockedVisibility: MemoryVisibility.public,
      initialCategory: _selectedCategory ?? CommunityCategory.moments,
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
                  visibility: MemoryVisibility.public,
                  category: category,
                  memoryDate: memoryDate,
                );
            _showSnack('Shared to Social Community 🌸');
          },
    );
  }

  Future<void> _confirmDelete(MemoryPost post) async {
    final confirm = await showDearlyDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this Community post?'),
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
      _showSnack('Post deleted.');
    } catch (_) {
      _showSnack('Couldn’t delete that post right now.');
    }
  }

  Future<void> _openReportPost(MemoryPost post) async {
    final submitted = await ReportCommunitySheet.show(
      context,
      targetType: CommunityReportTargetType.post,
      previewText: post.caption.trim().isNotEmpty
          ? post.caption.trim()
          : '[Photo post]',
      onSubmit: (reason, details) => ref
          .read(memoriesProvider.notifier)
          .reportCommunityPost(post: post, reason: reason, details: details),
    );
    if (submitted == true && mounted) {
      _showSnack('Report sent to the moderator. Thank you for helping 💕');
    }
  }

  Future<void> _confirmModDelete(MemoryPost post) async {
    final confirm = await confirmModDelete(
      context,
      target: CommunityReportTargetType.post,
      preview: post.caption,
    );
    if (confirm != true || !mounted) return;
    try {
      await ref.read(memoriesProvider.notifier).modDeletePost(post);
      _showSnack('Community post removed by moderator 🛡️');
    } catch (_) {
      _showSnack('Couldn’t mod-delete that post right now.');
    }
  }

  Future<void> _sendPostToPartner(MemoryPost post, String note) async {
    await ref
        .read(coupleMessagesProvider.notifier)
        .sendMessage(body: note, sharedPostId: post.id);
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    _showSnack(
      'Sent to your private chat 💌',
      action: router == null
          ? null
          : SnackBarAction(
              label: 'Open Chat',
              onPressed: () => router.push('/chat'),
            ),
    );
  }

  void _maybeHandleDeepLink(List<MemoryPost> publicPosts) {
    final postId = widget.initialPostId;
    if (postId == null || postId.isEmpty) return;
    final key = '$postId:${widget.highlightCommentId ?? ''}';
    if (_handledDeepLinkKey == key) return;
    final match = publicPosts.where((p) => p.id == postId).firstOrNull;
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
    final myUserId = ref.watch(memoriesCurrentUserIdProvider);
    final isDeveloper =
        ref.watch(isAppDeveloperProvider).asData?.value ?? false;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final feed = feedAsync.asData?.value ?? const MemoriesFeedState();
    final allPublicPosts = MemoryFeedLogic.filterCommunityPosts(
      posts: feed.posts,
    );
    _maybeHandleDeepLink(allPublicPosts);

    final visiblePosts = MemoryFeedLogic.filterCommunityPosts(
      posts: feed.posts,
      category: _selectedCategory,
      sort: _sort,
      reactionsByPost: feed.reactionsByPost,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Social Community'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () {
                context.impactFeedback();
                _openComposer();
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Post'),
            ),
          ),
        ],
      ),
      body: DearlyBackground(
        ambient: true,
        child: SafeArea(
          top: false,
          child: RefreshIndicator(
            color: palette.primaryDeep,
            backgroundColor: palette.cardSurface,
            onRefresh: () => ref.read(memoriesProvider.notifier).refresh(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                Text(
                  'Warm moments shared by couples · updates live 🌸',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 12),
                PastelCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 50,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final cat in [
                                null,
                                ...CommunityCategory.values,
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    showCheckmark: false,
                                    label: Text(cat?.chipLabel ?? 'All'),
                                    selected: _selectedCategory == cat,
                                    onSelected: (_) {
                                      if (_selectedCategory == cat) return;
                                      context.selectionFeedback();
                                      setState(() => _selectedCategory = cat);
                                    },
                                    backgroundColor: palette.background,
                                    selectedColor: palette.accentGlow,
                                    labelStyle: text.labelLarge?.copyWith(
                                      color: palette.textPrimary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    side: BorderSide(
                                      color: _selectedCategory == cat
                                          ? palette.primaryDeep
                                          : palette.cardBorder,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      PastelSelector(
                        labels: [
                          for (final sort in CommunitySort.values) sort.label,
                        ],
                        selectedIndex: _sort.index,
                        onChanged: (i) =>
                            setState(() => _sort = CommunitySort.values[i]),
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
                          Icons.public_rounded,
                          color: palette.emphasis,
                          size: 36,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Loading Social Community…',
                          style: text.titleMedium,
                        ),
                      ],
                    ),
                  )
                else if (feedAsync.hasError && visiblePosts.isEmpty)
                  PastelCard(
                    child: Column(
                      children: [
                        Text(
                          'Couldn’t load Community right now',
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          icon: const Icon(Icons.refresh_rounded),
                          onPressed: () => ref.invalidate(memoriesProvider),
                          label: const Text('Try again'),
                        ),
                      ],
                    ),
                  )
                else if (visiblePosts.isEmpty)
                  CozyEntrance(
                    child: PastelCard(
                      child: Column(
                        children: [
                          const Text('🌸', style: TextStyle(fontSize: 38)),
                          const SizedBox(height: 10),
                          Text(
                            _selectedCategory == null
                                ? 'No Community posts yet'
                                : 'No ${_selectedCategory!.label} posts yet',
                            textAlign: TextAlign.center,
                            style: text.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Be the first couple to share a sunny moment with the community!',
                            textAlign: TextAlign.center,
                            style: text.bodyMedium,
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: _openComposer,
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: const Text('Share First Post'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < visiblePosts.length; i++) ...[
                    if (i > 0) const SizedBox(height: 16),
                    MemoryPostCard(
                      key: ValueKey(visiblePosts[i].id),
                      post: visiblePosts[i],
                      author: feed.authorsById[visiblePosts[i].authorId],
                      myUserId: myUserId,
                      comments: feed.commentsFor(visiblePosts[i].id),
                      reactions: feed.reactionsFor(visiblePosts[i].id),
                      onToggleReaction: (emoji) async {
                        try {
                          await ref
                              .read(memoriesProvider.notifier)
                              .toggleReaction(
                                postId: visiblePosts[i].id,
                                emoji: emoji,
                              );
                        } catch (_) {
                          _showSnack('Couldn’t update reaction right now.');
                        }
                      },
                      onOpenComments: () => MemoryCommentsSheet.show(
                        context,
                        post: visiblePosts[i],
                      ),
                      onSendToPartner: (note) =>
                          _sendPostToPartner(visiblePosts[i], note),
                      onDelete: visiblePosts[i].isOwnedBy(myUserId)
                          ? () => _confirmDelete(visiblePosts[i])
                          : null,
                      onReport: () => _openReportPost(visiblePosts[i]),
                      onModDelete: isDeveloper
                          ? () => _confirmModDelete(visiblePosts[i])
                          : null,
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
