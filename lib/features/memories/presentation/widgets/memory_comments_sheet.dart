import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'mod_delete_dialog.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/profile_preview_sheet.dart';
import '../../../home/domain/dashboard_models.dart';
import '../../../onboarding/presentation/couple_state_provider.dart';
import '../../../settings/presentation/feedback_providers.dart';
import '../../domain/community_moderation_models.dart';
import '../../domain/memory_models.dart';
import '../memories_providers.dart';
import 'report_community_sheet.dart';

class MemoryCommentsSheet extends ConsumerStatefulWidget {
  const MemoryCommentsSheet({
    super.key,
    required this.post,
    this.highlightCommentId,
  });

  final MemoryPost post;
  final String? highlightCommentId;

  static Future<void> show(
    BuildContext context, {
    required MemoryPost post,
    String? highlightCommentId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => MemoryCommentsSheet(
        post: post,
        highlightCommentId: highlightCommentId,
      ),
    );
  }

  @override
  ConsumerState<MemoryCommentsSheet> createState() =>
      _MemoryCommentsSheetState();
}

class _MemoryCommentsSheetState extends ConsumerState<MemoryCommentsSheet> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _highlightKey = GlobalKey();
  MemoryComment? _replyingTo;
  bool _sending = false;
  bool _didScrollToHighlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToHighlight());
  }

  void _scrollToHighlight() {
    if (_didScrollToHighlight || widget.highlightCommentId == null) return;
    final ctx = _highlightKey.currentContext;
    if (ctx != null) {
      _didScrollToHighlight = true;
      Scrollable.ensureVisible(
        ctx,
        duration: context.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 300),
        alignment: 0.3,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    context.impactFeedback();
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

  Future<void> _reportComment(MemoryComment comment) async {
    if (!widget.post.isPublic) return;
    final submitted = await ReportCommunitySheet.show(
      context,
      targetType: CommunityReportTargetType.comment,
      previewText: comment.body,
      onSubmit: (reason, details) => ref
          .read(memoriesProvider.notifier)
          .reportCommunityComment(
            post: widget.post,
            comment: comment,
            reason: reason,
            details: details,
          ),
    );
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Comment reported to the moderator 💕')),
        );
    }
  }

  Future<void> _confirmModDeleteComment(MemoryComment comment) async {
    if (!widget.post.isPublic) return;
    final confirm = await confirmModDelete(
      context,
      target: CommunityReportTargetType.comment,
      preview: comment.body,
    );
    if (confirm != true || !mounted) return;
    try {
      await ref
          .read(memoriesProvider.notifier)
          .modDeleteComment(postId: widget.post.id, commentId: comment.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Comment removed by moderator 🛡️')),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Couldn’t mod-delete comment right now.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed =
        ref.watch(memoriesProvider).asData?.value ?? const MemoriesFeedState();
    final myUserId = ref.watch(memoriesCurrentUserIdProvider);
    final isDeveloper =
        ref.watch(isAppDeveloperProvider).asData?.value ?? false;
    final comments = feed.commentsFor(widget.post.id);
    final threads = MemoryFeedLogic.buildCommentThreads(comments);
    final authors = feed.authorsById;
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    ProfilePreviewData previewFor(String userId) {
      final author = authors[userId];
      if (author != null) {
        return ProfilePreviewData.fromMemoryAuthor(
          author,
          myUserId: myUserId,
          myProfile: session?.profile,
          partnerProfile: session?.partnerProfile,
        );
      }
      return ProfilePreviewData(
        userId: userId,
        nickname: userId == myUserId ? 'You' : 'Dearly Member',
        isSelf: userId == myUserId,
      );
    }

    if (!_didScrollToHighlight &&
        widget.highlightCommentId != null &&
        comments.any((c) => c.id == widget.highlightCommentId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToHighlight());
    }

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
                                'Leave a sweet note on this post!',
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
                          final isRootHighlighted =
                              widget.highlightCommentId == thread.root.id;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _CommentRow(
                                key: isRootHighlighted
                                    ? _highlightKey
                                    : ValueKey(thread.root.id),
                                comment: thread.root,
                                author: authors[thread.root.authorId],
                                authorName: authorName(thread.root.authorId),
                                profilePreview: previewFor(
                                  thread.root.authorId,
                                ),
                                highlighted: isRootHighlighted,
                                canDelete: thread.root.canDelete(
                                  userId: myUserId,
                                  postAuthorId: widget.post.authorId,
                                ),
                                onReply: () {
                                  setState(() => _replyingTo = thread.root);
                                  _focusNode.requestFocus();
                                },
                                onDelete: () => _deleteComment(thread.root),
                                onReport: widget.post.isPublic
                                    ? () => _reportComment(thread.root)
                                    : null,
                                onModDelete: widget.post.isPublic && isDeveloper
                                    ? () =>
                                          _confirmModDeleteComment(thread.root)
                                    : null,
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
                                          key:
                                              widget.highlightCommentId ==
                                                  thread.replies[i].id
                                              ? _highlightKey
                                              : ValueKey(thread.replies[i].id),
                                          comment: thread.replies[i],
                                          author:
                                              authors[thread
                                                  .replies[i]
                                                  .authorId],
                                          authorName: authorName(
                                            thread.replies[i].authorId,
                                          ),
                                          profilePreview: previewFor(
                                            thread.replies[i].authorId,
                                          ),
                                          isReply: true,
                                          highlighted:
                                              widget.highlightCommentId ==
                                              thread.replies[i].id,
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
                                          onReport: widget.post.isPublic
                                              ? () => _reportComment(
                                                  thread.replies[i],
                                                )
                                              : null,
                                          onModDelete:
                                              widget.post.isPublic &&
                                                  isDeveloper
                                              ? () => _confirmModDeleteComment(
                                                  thread.replies[i],
                                                )
                                              : null,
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
    super.key,
    required this.comment,
    required this.author,
    required this.authorName,
    this.profilePreview,
    required this.canDelete,
    required this.onReply,
    required this.onDelete,
    this.onReport,
    this.onModDelete,
    this.isReply = false,
    this.highlighted = false,
  });

  final MemoryComment comment;
  final MemoryAuthor? author;
  final String authorName;
  final ProfilePreviewData? profilePreview;
  final bool canDelete;
  final VoidCallback onReply;
  final VoidCallback onDelete;
  final VoidCallback? onReport;
  final VoidCallback? onModDelete;
  final bool isReply;
  final bool highlighted;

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
          profilePreview: profilePreview,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            decoration: BoxDecoration(
              color: highlighted
                  ? Color.alphaBlend(palette.selectionGlow, palette.surfaceSoft)
                  : isReply
                  ? palette.surfaceSoft.withValues(alpha: 0.48)
                  : palette.surfaceSoft.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: highlighted ? palette.primaryDeep : palette.cardBorder,
                width: highlighted ? 1.8 : 1.0,
              ),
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
                    if (onReport != null || onModDelete != null) ...[
                      const SizedBox(width: 2),
                      PopupMenuButton<String>(
                        key: ValueKey('comment-options-menu-${comment.id}'),
                        tooltip: 'Comment options',
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        icon: Icon(
                          Icons.more_horiz_rounded,
                          size: 18,
                          color: palette.textSecondary,
                        ),
                        onSelected: (value) {
                          if (value == 'report') {
                            onReport?.call();
                          } else if (value == 'mod_delete') {
                            onModDelete?.call();
                          }
                        },
                        itemBuilder: (context) {
                          final errorColor = Theme.of(context)
                              .colorScheme
                              .error;
                          return [
                            if (onReport != null)
                              PopupMenuItem(
                                key: ValueKey(
                                  'comment-report-action-${comment.id}',
                                ),
                                value: 'report',
                                child: const Row(
                                  children: [
                                    Icon(Icons.flag_outlined, size: 18),
                                    SizedBox(width: 10),
                                    Text('Report'),
                                  ],
                                ),
                              ),
                            if (onModDelete != null)
                              PopupMenuItem(
                                key: ValueKey(
                                  'comment-mod-delete-action-${comment.id}',
                                ),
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
