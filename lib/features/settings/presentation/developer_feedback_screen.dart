import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/dearly_avatar.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../home/domain/dashboard_models.dart' show formatRelativeTime;
import '../domain/feedback_models.dart';
import 'feedback_providers.dart';

/// Developer-only inbox for reviewing, triaging, and resolving user bug reports,
/// suggestions, and feedback. Strictly guarded by `is_app_developer()` on both
/// client and Postgres RLS.
class DeveloperFeedbackScreen extends ConsumerStatefulWidget {
  const DeveloperFeedbackScreen({super.key});

  @override
  ConsumerState<DeveloperFeedbackScreen> createState() =>
      _DeveloperFeedbackScreenState();
}

class _DeveloperFeedbackScreenState
    extends ConsumerState<DeveloperFeedbackScreen> {
  FeedbackCategory? _selectedCategory;
  FeedbackStatus? _selectedStatus;

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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

  @override
  Widget build(BuildContext context) {
    final isDevAsync = ref.watch(isAppDeveloperProvider);
    final feedbackAsync = ref.watch(developerFeedbackProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Developer Feedback Inbox'),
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
            onPressed: () =>
                ref.read(developerFeedbackProvider.notifier).refresh(),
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

              final allItems =
                  feedbackAsync.asData?.value ?? const <AppFeedbackItem>[];
              final filtered = allItems.where((item) {
                if (_selectedCategory != null &&
                    item.category != _selectedCategory) {
                  return false;
                }
                if (_selectedStatus != null && item.status != _selectedStatus) {
                  return false;
                }
                return true;
              }).toList();

              return RefreshIndicator(
                color: palette.primaryDeep,
                backgroundColor: palette.cardSurface,
                onRefresh: () =>
                    ref.read(developerFeedbackProvider.notifier).refresh(),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 36),
                  children: [
                    PastelCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Filter by Category',
                            style: text.labelLarge?.copyWith(
                              color: palette.emphasis,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ChoiceChip(
                                label: const Text('All'),
                                selected: _selectedCategory == null,
                                onSelected: (_) =>
                                    setState(() => _selectedCategory = null),
                                shape: const StadiumBorder(),
                              ),
                              for (final cat in FeedbackCategory.values)
                                ChoiceChip(
                                  label: Text('${cat.emoji} ${cat.shortLabel}'),
                                  selected: _selectedCategory == cat,
                                  onSelected: (_) =>
                                      setState(() => _selectedCategory = cat),
                                  shape: const StadiumBorder(),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Filter by Status',
                            style: text.labelLarge?.copyWith(
                              color: palette.emphasis,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              ChoiceChip(
                                label: Text('All (${allItems.length})'),
                                selected: _selectedStatus == null,
                                onSelected: (_) =>
                                    setState(() => _selectedStatus = null),
                                shape: const StadiumBorder(),
                              ),
                              for (final st in FeedbackStatus.values)
                                ChoiceChip(
                                  label: Text(
                                    '${st.emoji} ${st.label} (${allItems.where((i) => i.status == st).length})',
                                  ),
                                  selected: _selectedStatus == st,
                                  onSelected: (_) =>
                                      setState(() => _selectedStatus = st),
                                  shape: const StadiumBorder(),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (feedbackAsync.isLoading && allItems.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: palette.primary,
                          ),
                        ),
                      )
                    else if (filtered.isEmpty)
                      PastelCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 32,
                        ),
                        child: Column(
                          children: [
                            const Text('📬', style: TextStyle(fontSize: 34)),
                            const SizedBox(height: 10),
                            Text(
                              allItems.isEmpty
                                  ? 'Inbox is empty'
                                  : 'No matching reports',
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
                        _FeedbackInboxCard(
                          key: ValueKey(filtered[i].id),
                          item: filtered[i],
                          onUpdateStatus: (status) =>
                              _setStatus(filtered[i], status),
                        ),
                      ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FeedbackInboxCard extends StatelessWidget {
  const _FeedbackInboxCard({
    super.key,
    required this.item,
    required this.onUpdateStatus,
  });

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
                    color: palette.emphasis,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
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
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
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
                'This feedback inbox is private to the app developer.',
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
