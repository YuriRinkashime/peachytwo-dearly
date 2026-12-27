import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../memories/presentation/widgets/mod_delete_dialog.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/dearly_avatar.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../../core/widgets/pastel_selector.dart';
import '../../../core/widgets/swipe_section.dart';
import '../../home/domain/dashboard_models.dart' show formatRelativeTime;
import '../../memories/community_screen.dart';
import '../../memories/domain/community_moderation_models.dart';
import '../../memories/presentation/memories_providers.dart';
import '../domain/feedback_models.dart';
import 'feedback_providers.dart';

/// Developer-only inbox with two tabs:
///   0 = Feedback (bug reports, suggestions & general feedback)
///   1 = Community Reports (review, jump to post, dismiss, or mod-delete)
/// Strictly guarded by `is_app_developer()` on both client and Postgres RLS.
class DeveloperFeedbackScreen extends ConsumerStatefulWidget {
  const DeveloperFeedbackScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<DeveloperFeedbackScreen> createState() =>
      _DeveloperFeedbackScreenState();
}

class _DeveloperFeedbackScreenState
    extends ConsumerState<DeveloperFeedbackScreen> {
  late int _activeTab = widget.initialTab.clamp(0, 1);
  int _replayToken = 0;

  FeedbackCategory? _selectedCategory;
  FeedbackStatus? _selectedStatus;
  CommunityReportStatus? _selectedReportStatus;

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _selectTab(int index) {
    if (index == _activeTab) return;
    setState(() {
      _activeTab = index;
      _replayToken++;
    });
  }

  Future<void> _refreshActive() async {
    await Future.wait([
      ref.read(developerFeedbackProvider.notifier).refresh(),
      ref.read(developerCommunityReportsProvider.notifier).refresh(),
    ]);
  }

  Future<void> _setStatus(AppFeedbackItem item, FeedbackStatus status) async {
    context.selectionFeedback();
    try {
      await ref
          .read(developerFeedbackProvider.notifier)
          .updateStatus(item.id, status);
      _showSnack('Marked as ${status.label} ${status.emoji}');
    } catch (_) {
      _showSnack('Couldn’t update feedback status right now.');
    }
  }

  Future<void> _setReportStatus(
    CommunityReportItem report,
    CommunityReportStatus status,
  ) async {
    context.selectionFeedback();
    try {
      await ref
          .read(developerCommunityReportsProvider.notifier)
          .updateStatus(report.id, status);
      _showSnack('Report marked ${status.label} ${status.emoji}');
    } catch (_) {
      _showSnack('Couldn’t update report status right now.');
    }
  }

  Future<void> _confirmModDeleteReport(CommunityReportItem report) async {
    final isComment = report.targetType == CommunityReportTargetType.comment;
    final confirmed = await confirmModDelete(
      context,
      target: report.targetType,
      preview: report.targetPreview,
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(developerCommunityReportsProvider.notifier)
          .modDeleteReportedTarget(report);
      _showSnack(
        isComment
            ? 'Reported comment removed 🛡️'
            : 'Reported Community post removed 🛡️',
      );
    } catch (_) {
      _showSnack('Couldn’t mod-delete that item right now.');
    }
  }

  void _jumpToReportedPost(CommunityReportItem report) {
    final postId = report.postId;
    if (postId == null || postId.isEmpty) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final params = <String, String>{
        'postId': postId,
        if (report.commentId != null && report.commentId!.isNotEmpty)
          'commentId': report.commentId!,
      };
      final uri = Uri(path: '/community', queryParameters: params);
      router.push(uri.toString());
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CommunityScreen(
            initialPostId: postId,
            highlightCommentId: report.commentId,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDevAsync = ref.watch(isAppDeveloperProvider);
    final feedbackAsync = ref.watch(developerFeedbackProvider);
    final reportsAsync = ref.watch(developerCommunityReportsProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Developer Inbox'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/settings'),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: isDevAsync.asData?.value == true ? _refreshActive : null,
          ),
        ],
      ),
      body: DearlyBackground(
        child: SafeArea(
          child: isDevAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: palette.primary),
            ),
            error: (_, _) => const _AccessDeniedState(),
            data: (isDev) {
              if (!isDev) return const _AccessDeniedState();

              final allFeedback =
                  feedbackAsync.asData?.value ?? const <AppFeedbackItem>[];
              final allReports =
                  reportsAsync.asData?.value ?? const <CommunityReportItem>[];
              final openReports = allReports.where(
                (r) => r.status == CommunityReportStatus.open,
              );
              final newFeedback = allFeedback.where(
                (f) => f.status == FeedbackStatus.newReport,
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                    child: PastelSelector(
                      labels: const ['Feedback', 'Community Reports'],
                      selectedIndex: _activeTab,
                      counts: [newFeedback.length, openReports.length],
                      onChanged: _selectTab,
                    ),
                  ),
                  Expanded(
                    child: SwipeSection(
                      index: _activeTab,
                      length: 2,
                      onChanged: _selectTab,
                      child: CozyReplayScope(
                        token: _replayToken,
                        child: RefreshIndicator(
                          color: palette.primaryDeep,
                          backgroundColor: palette.cardSurface,
                          onRefresh: _refreshActive,
                          child:
                              (_activeTab == 0
                                  ? feedbackAsync.hasError
                                  : reportsAsync.hasError)
                              ? Center(
                                  child: TextButton.icon(
                                    onPressed: _refreshActive,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: const Text(
                                      "Couldn’t load inbox. Retry",
                                    ),
                                  ),
                                )
                              : _activeTab == 0
                              ? _buildFeedbackList(
                                  context,
                                  palette: palette,
                                  text: text,
                                  feedbackAsync: feedbackAsync,
                                  allItems: allFeedback,
                                )
                              : _buildReportsList(
                                  context,
                                  palette: palette,
                                  text: text,
                                  reportsAsync: reportsAsync,
                                  allReports: allReports,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _filterMenu({
    required List<String> labels,
    required int index,
    required ValueChanged<int> onChanged,
  }) {
    final p = context.dearlyPalette;
    return Material(
      color: index == 0 ? p.cardSurface : p.surfaceSoft,
      shape: StadiumBorder(
        side: BorderSide(color: index == 0 ? p.cardBorder : p.primaryDeep),
      ),
      child: PopupMenuButton<int>(
        initialValue: index,
        onSelected: onChanged,
        tooltip: labels.first,
        itemBuilder: (_) => [
          for (final (i, label) in labels.indexed)
            CheckedPopupMenuItem(
              value: i,
              checked: index == i,
              child: Text(label),
            ),
        ],
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  labels[index],
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: p.textPrimary),
                ),
              ),
              Icon(Icons.expand_more_rounded, color: p.emphasis, size: 19),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackList(
    BuildContext context, {
    required DearlyPalette palette,
    required TextTheme text,
    required AsyncValue<List<AppFeedbackItem>> feedbackAsync,
    required List<AppFeedbackItem> allItems,
  }) {
    final filtered = allItems.where((item) {
      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }
      if (_selectedStatus != null && item.status != _selectedStatus) {
        return false;
      }
      return true;
    }).toList();

    return ListView(
      key: const PageStorageKey('inbox-feedback'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        CozyEntrance(
          child: Row(
            children: [
              Expanded(
                child: _filterMenu(
                  labels: [
                    'All categories',
                    for (final cat in FeedbackCategory.values) cat.shortLabel,
                  ],
                  index: (_selectedCategory?.index ?? -1) + 1,
                  onChanged: (i) => setState(
                    () => _selectedCategory = i == 0
                        ? null
                        : FeedbackCategory.values[i - 1],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _filterMenu(
                  labels: [
                    'All (${allItems.length})',
                    for (final st in FeedbackStatus.values)
                      '${st.label} (${allItems.where((f) => f.status == st).length})',
                  ],
                  index: (_selectedStatus?.index ?? -1) + 1,
                  onChanged: (i) => setState(
                    () => _selectedStatus = i == 0
                        ? null
                        : FeedbackStatus.values[i - 1],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (feedbackAsync.isLoading && allItems.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: CircularProgressIndicator(color: palette.primary),
            ),
          )
        else if (filtered.isEmpty)
          PastelCard(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              children: [
                const Text('📬', style: TextStyle(fontSize: 34)),
                const SizedBox(height: 10),
                Text(
                  allItems.isEmpty ? 'Inbox is empty' : 'No matching feedback',
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  allItems.isEmpty
                      ? 'New bug reports and suggestions will show up here.'
                      : 'Try clearing one of your category or status filters.',
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < filtered.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            CozyEntrance(
              delayMs: 40 + i * 25,
              key: ValueKey(filtered[i].id),
              child: _FeedbackInboxCard(
                item: filtered[i],
                onUpdateStatus: (status) => _setStatus(filtered[i], status),
              ),
            ),
          ],
      ],
    );
  }

  Widget _buildReportsList(
    BuildContext context, {
    required DearlyPalette palette,
    required TextTheme text,
    required AsyncValue<List<CommunityReportItem>> reportsAsync,
    required List<CommunityReportItem> allReports,
  }) {
    final filtered = allReports.where((report) {
      if (_selectedReportStatus != null &&
          report.status != _selectedReportStatus) {
        return false;
      }
      return true;
    }).toList();

    return ListView(
      key: const PageStorageKey('inbox-reports'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        CozyEntrance(
          child: ScrollingSegments(
            labels: [
              'All (${allReports.length})',
              for (final st in CommunityReportStatus.values)
                '${st.label} (${allReports.where((r) => r.status == st).length})',
            ],
            index: (_selectedReportStatus?.index ?? -1) + 1,
            onChanged: (i) => setState(
              () => _selectedReportStatus = i == 0
                  ? null
                  : CommunityReportStatus.values[i - 1],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (reportsAsync.isLoading && allReports.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(
              child: CircularProgressIndicator(color: palette.primary),
            ),
          )
        else if (filtered.isEmpty)
          PastelCard(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              children: [
                const Text('🛡️', style: TextStyle(fontSize: 34)),
                const SizedBox(height: 10),
                Text(
                  allReports.isEmpty
                      ? 'No Community reports'
                      : 'No matching reports',
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  allReports.isEmpty
                      ? 'Reports on public posts and comments will appear here.'
                      : 'Try switching the status filter above.',
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < filtered.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            CozyEntrance(
              delayMs: 40 + i * 25,
              key: ValueKey('community-report-${filtered[i].id}'),
              child: _CommunityReportCard(
                report: filtered[i],
                onJumpToPost: filtered[i].canJumpToPost
                    ? () => _jumpToReportedPost(filtered[i])
                    : null,
                onDismiss: () => _setReportStatus(
                  filtered[i],
                  CommunityReportStatus.dismissed,
                ),
                onMarkReviewed: () => _setReportStatus(
                  filtered[i],
                  CommunityReportStatus.reviewed,
                ),
                onModDelete:
                    filtered[i].targetExists &&
                        filtered[i].status != CommunityReportStatus.removed
                    ? () => _confirmModDeleteReport(filtered[i])
                    : null,
              ),
            ),
          ],
      ],
    );
  }
}

class _CommunityReportCard extends StatelessWidget {
  const _CommunityReportCard({
    required this.report,
    this.onJumpToPost,
    required this.onDismiss,
    required this.onMarkReviewed,
    this.onModDelete,
  });

  final CommunityReportItem report;
  final VoidCallback? onJumpToPost;
  final VoidCallback onDismiss;
  final VoidCallback onMarkReviewed;
  final VoidCallback? onModDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final errorColor = Theme.of(context).colorScheme.error;

    return PastelCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DearlyAvatar(avatarUrl: report.reporterAvatarUrl, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reported by ${report.reporterLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall,
                    ),
                    Text(
                      formatRelativeTime(report.createdAt),
                      style: text.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  '${report.status.emoji} ${report.status.label}',
                  style: text.labelSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.accentGlow.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  '${report.reason.emoji} ${report.reason.label}',
                  style: text.labelSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  report.targetType.label,
                  style: text.labelSmall?.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${report.targetType.label} by ${report.targetAuthorLabel}',
                  style: text.labelSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  report.targetPreview.isNotEmpty
                      ? report.targetPreview
                      : '[No text preview]',

                  style: text.bodyMedium?.copyWith(
                    color: palette.textPrimary,
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
          if (report.details.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Note: ${report.details}',
              style: text.bodySmall?.copyWith(color: palette.textPrimary),
            ),
          ],
          const Divider(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onJumpToPost != null)
                OutlinedButton.icon(
                  onPressed: onJumpToPost,
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: const Text('View Post'),
                ),
              if (report.status != CommunityReportStatus.reviewed &&
                  report.status != CommunityReportStatus.removed)
                OutlinedButton.icon(
                  onPressed: onMarkReviewed,
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: const Text('Reviewed'),
                ),
              if (report.status != CommunityReportStatus.dismissed &&
                  report.status != CommunityReportStatus.removed)
                TextButton(onPressed: onDismiss, child: const Text('Dismiss')),
              if (onModDelete != null)
                TextButton.icon(
                  key: ValueKey('report-mod-delete-${report.id}'),
                  style: TextButton.styleFrom(foregroundColor: errorColor),
                  onPressed: onModDelete,
                  icon: const Icon(Icons.gpp_bad_outlined, size: 17),
                  label: const Text('Mod Delete'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeedbackInboxCard extends StatelessWidget {
  const _FeedbackInboxCard({required this.item, required this.onUpdateStatus});

  final AppFeedbackItem item;
  final ValueChanged<FeedbackStatus> onUpdateStatus;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return PastelCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DearlyAvatar(avatarUrl: item.submitterAvatarUrl, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.submitterLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall,
                    ),
                    Text(
                      formatRelativeTime(item.createdAt),
                      style: text.bodySmall?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceSoft,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  '${item.status.emoji} ${item.status.label}',
                  style: text.labelSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.accentGlow.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  '${item.category.emoji} ${item.category.label}',
                  style: text.labelSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (item.appVersion.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Text(
                    item.appVersion,
                    style: text.labelSmall?.copyWith(
                      color: palette.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(item.subject, style: text.titleMedium),
          const SizedBox(height: 6),
          Text(
            item.message,
            style: text.bodyMedium?.copyWith(
              color: palette.textPrimary,
              height: 1.42,
            ),
          ),
          if (item.deviceInfo.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              item.deviceInfo,
              style: text.bodySmall?.copyWith(fontSize: 11.5),
            ),
          ],
          const Divider(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (item.status != FeedbackStatus.reviewed)
                OutlinedButton.icon(
                  onPressed: () => onUpdateStatus(FeedbackStatus.reviewed),
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: const Text('Mark Reviewed'),
                ),
              if (item.status != FeedbackStatus.resolved)
                FilledButton.icon(
                  onPressed: () => onUpdateStatus(FeedbackStatus.resolved),
                  icon: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 17,
                  ),
                  label: const Text('Mark Resolved'),
                ),
              if (item.status != FeedbackStatus.newReport)
                TextButton(
                  onPressed: () => onUpdateStatus(FeedbackStatus.newReport),
                  child: const Text('Reopen'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccessDeniedState extends StatelessWidget {
  const _AccessDeniedState();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: PastelCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🔒', style: TextStyle(fontSize: 36)),
              const SizedBox(height: 10),
              Text('Developer access only', style: text.titleLarge),
              const SizedBox(height: 6),
              Text(
                'This developer inbox is private to the app developer.',
                style: text.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
