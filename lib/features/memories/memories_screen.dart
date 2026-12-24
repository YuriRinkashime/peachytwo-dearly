import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/cozy_motion.dart';
import '../../core/widgets/pastel_card.dart';
import '../../core/widgets/pastel_selector.dart';
import '../home/presentation/dashboard_providers.dart';
import 'domain/memory_models.dart';
import 'presentation/memories_providers.dart';
import 'presentation/widgets/memory_comments_sheet.dart';
import 'presentation/widgets/memory_composer_sheet.dart';
import 'presentation/widgets/memory_post_card.dart';

class MemoriesScreen extends ConsumerStatefulWidget {
  const MemoriesScreen({super.key});

  @override
  ConsumerState<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends ConsumerState<MemoriesScreen> {
  MemoryFeedTab _tab = MemoryFeedTab.ourMemories;

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openComposer() async {
    await MemoryComposerSheet.show(
      context,
      initialVisibility: _tab == MemoryFeedTab.community
          ? MemoryVisibility.public
          : MemoryVisibility.private,
      onSubmit:
          ({
            required caption,
            photoFile,
            required visibility,
            required memoryDate,
          }) async {
            await ref
                .read(memoriesProvider.notifier)
                .createPost(
                  caption: caption,
                  photoFile: photoFile,
                  visibility: visibility,
                  memoryDate: memoryDate,
                );
            _showSnack(
              visibility == MemoryVisibility.public
                  ? 'Shared to Community & Our Memories 🌸'
                  : 'Saved to Our Memories 💕',
            );
          },
    );
  }

  Future<void> _confirmDelete(MemoryPost post) async {
    final confirm = await showDialog<bool>(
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

  @override
  Widget build(BuildContext context) {
    final feedAsync = ref.watch(memoriesProvider);
    final coupleId = ref.watch(activeCoupleIdProvider);
    final myUserId = ref.watch(memoriesCurrentUserIdProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final feed = feedAsync.asData?.value ?? const MemoriesFeedState();
    final visiblePosts = MemoryFeedLogic.filterForTab(
      posts: feed.posts,
      tab: _tab,
      coupleId: coupleId,
    );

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
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 112),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Memories', style: text.headlineSmall),
                        const SizedBox(height: 2),
                        Text(
                          _tab == MemoryFeedTab.ourMemories
                              ? 'Your shared scrapbook'
                              : 'Sweet moments shared by couples',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      _openComposer();
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(
                      Icons.add_photo_alternate_rounded,
                      size: 19,
                    ),
                    label: const Text('Post'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PastelSelector(
                flat: context.reduceMotion,
                labels: [
                  MemoryFeedTab.ourMemories.label,
                  MemoryFeedTab.community.label,
                ],
                selectedIndex: _tab.index,
                onChanged: (idx) {
                  setState(() => _tab = MemoryFeedTab.values[idx]);
                },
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
              else if (feedAsync.hasError && visiblePosts.isEmpty)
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
              else if (visiblePosts.isEmpty)
                CozyEntrance(
                  child: PastelCard(
                    child: Column(
                      children: [
                        Text(
                          _tab == MemoryFeedTab.ourMemories ? '📸' : '🌸',
                          style: const TextStyle(fontSize: 38),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _tab == MemoryFeedTab.ourMemories
                              ? 'Your scrapbook is waiting'
                              : 'No community memories yet',
                          textAlign: TextAlign.center,
                          style: text.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _tab == MemoryFeedTab.ourMemories
                              ? 'Capture a photo or tiny story from today — keep it just for the two of you or share it publicly.'
                              : 'Be the first couple to share a sunny memory with the community!',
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
                    onToggleVisibility: visiblePosts[i].isOwnedBy(myUserId)
                        ? () async {
                            try {
                              await ref
                                  .read(memoriesProvider.notifier)
                                  .toggleVisibility(visiblePosts[i]);
                              _showSnack(
                                visiblePosts[i].isPublic
                                    ? 'Moved to Just Us 🔒'
                                    : 'Shared to Community 🌸',
                              );
                            } catch (_) {
                              _showSnack('Couldn’t update privacy right now.');
                            }
                          }
                        : null,
                    onDelete: visiblePosts[i].isOwnedBy(myUserId)
                        ? () => _confirmDelete(visiblePosts[i])
                        : null,
                  ),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
