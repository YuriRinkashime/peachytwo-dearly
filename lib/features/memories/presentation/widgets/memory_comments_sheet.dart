import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../home/domain/dashboard_models.dart';
import '../../domain/memory_models.dart';
import '../memories_providers.dart';

class MemoryCommentsSheet extends ConsumerStatefulWidget {
  const MemoryCommentsSheet({super.key, required this.post});

  final MemoryPost post;

  static Future<void> show(BuildContext context, {required MemoryPost post}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: context.reduceMotion
          ? AnimationStyle.noAnimation
          : null,
      builder: (_) => MemoryCommentsSheet(post: post),
    );
  }

  @override
  ConsumerState<MemoryCommentsSheet> createState() =>
      _MemoryCommentsSheetState();
}

class _MemoryCommentsSheetState extends ConsumerState<MemoryCommentsSheet> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  MemoryComment? _replyingTo;
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    HapticFeedback.lightImpact();
    setState(() => _sending = true);
    try {
      await ref
          .read(memoriesProvider.notifier)
          .addComment(
            postId: widget.post.id,
            body: text,
            parentCommentId: _replyingTo?.id,
          );
      if (!mounted) return;
      _controller.clear();
      setState(() => _replyingTo = null);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Couldn’t post comment right now.')),
        );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteComment(MemoryComment comment) async {
    try {
      await ref
          .read(memoriesProvider.notifier)
          .deleteComment(postId: widget.post.id, commentId: comment.id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Couldn’t delete comment right now.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed =
        ref.watch(memoriesProvider).asData?.value ?? const MemoriesFeedState();
    final myUserId = ref.watch(memoriesCurrentUserIdProvider);
    final comments = feed.commentsFor(widget.post.id);
    final threads = MemoryFeedLogic.buildCommentThreads(comments);
    final authors = feed.authorsById;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    String authorName(String userId) {
      if (userId == myUserId) {
        return authors[userId]?.displayName ?? 'You';
      }
      return authors[userId]?.displayName ?? 'Dearly Member';
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.68,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Row(
                  children: [
                    Text(
                      'Comments (${comments.length})',
                      style: text.titleLarge,
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: palette.cardBorder),
              Expanded(
                child: threads.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('💬', style: TextStyle(fontSize: 32)),
                              const SizedBox(height: 8),
                              Text('No comments yet', style: text.titleMedium),
                              const SizedBox(height: 4),
                              Text(
                                'Leave a sweet note on this memory!',
                                style: text.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                        itemCount: threads.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final thread = threads[index];
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _CommentRow(
                                comment: thread.root,
                                author: authors[thread.root.authorId],
                                authorName: authorName(thread.root.authorId),
                                canDelete: thread.root.canDelete(
                                  userId: myUserId,
                                  postAuthorId: widget.post.authorId,
                                ),
                                onReply: () {
                                  setState(() => _replyingTo = thread.root);
                                  _focusNode.requestFocus();
                                },
                                onDelete: () => _deleteComment(thread.root),
                              ),
                              if (thread.replies.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(
                                    left: 16,
                                    top: 8,
                                  ),
                                  padding: const EdgeInsets.only(left: 14),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      left: BorderSide(
                                        color: palette.cardBorder,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (
                                        var i = 0;
                                        i < thread.replies.length;
                                        i++
                                      ) ...[
                                        if (i > 0) const SizedBox(height: 10),
                                        _CommentRow(
                                          comment: thread.replies[i],
                                          author:
                                              authors[thread
                                                  .replies[i]
                                                  .authorId],
                                          authorName: authorName(
                                            thread.replies[i].authorId,
                                          ),
                                          isReply: true,
                                          canDelete: thread.replies[i]
                                              .canDelete(
                                                userId: myUserId,
                                                postAuthorId:
                                                    widget.post.authorId,
                                              ),
                                          onReply: () {
                                            setState(
                                              () => _replyingTo = thread.root,
                                            );
                                            _focusNode.requestFocus();
                                          },
                                          onDelete: () =>
                                              _deleteComment(thread.replies[i]),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
              ),
              Divider(height: 1, color: palette.cardBorder),
              if (_replyingTo != null)
                Container(
                  color: palette.surfaceSoft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.reply_rounded,
                        size: 16,
                        color: palette.emphasis,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Replying to ${authorName(_replyingTo!.authorId)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _replyingTo = null),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        maxLength: MemoryComment.maxBodyLength,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: _replyingTo != null
                              ? 'Write a reply…'
                              : 'Add a sweet comment…',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _sending ? null : _send,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: Icon(Icons.more_horiz_rounded, size: 18),
                            )
                          : const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({
    required this.comment,
    required this.author,
    required this.authorName,
    required this.canDelete,
    required this.onReply,
    required this.onDelete,
    this.isReply = false,
  });

  final MemoryComment comment;
  final MemoryAuthor? author;
  final String authorName;
  final bool canDelete;
  final VoidCallback onReply;
  final VoidCallback onDelete;
  final bool isReply;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DearlyAvatar(
          avatarUrl: author?.avatarUrl,
          size: isReply ? 28 : 34,
          borderWidth: 1,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            decoration: BoxDecoration(
              color: isReply
                  ? palette.surfaceSoft.withValues(alpha: 0.48)
                  : palette.surfaceSoft.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      formatRelativeTime(comment.createdAt),
                      style: text.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  comment.body,
                  style: text.bodyMedium?.copyWith(
                    color: palette.textPrimary,
                    height: 1.38,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onReply,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          'Reply',
                          style: text.labelSmall?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    if (canDelete) ...[
                      const SizedBox(width: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: onDelete,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Text(
                            'Delete',
                            style: text.labelSmall?.copyWith(
                              color: palette.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
