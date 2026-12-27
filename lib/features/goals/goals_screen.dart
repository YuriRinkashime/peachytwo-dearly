import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/cozy_motion.dart';
import '../../core/widgets/dearly_icons.dart';
import '../../core/widgets/dearly_avatar.dart';
import '../../core/widgets/pastel_card.dart';
import '../../core/widgets/pastel_selector.dart';
import '../../core/widgets/profile_preview_sheet.dart';
import '../../core/widgets/swipe_section.dart';
import '../onboarding/presentation/couple_state_provider.dart';
import 'presentation/goals_providers.dart';
import 'presentation/widgets/bucket_list_tab.dart';
import 'presentation/widgets/date_fund_tab.dart';
import 'presentation/widgets/time_capsules_tab.dart';

/// Full Couple Goals Hub:
/// 0 = Bucket List, 1 = Date Fund Savings Jars, 2 = Open-When Time Capsules.
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  static int tabIndexFromQuery(String? tab) {
    return switch (tab?.toLowerCase().trim()) {
      'fund' || 'savings' || 'date_fund' => 1,
      'capsules' || 'capsule' || 'time_capsules' => 2,
      _ => 0,
    };
  }

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  static const int _tabCount = 3;

  late int _activeTab = widget.initialTab.clamp(0, _tabCount - 1);
  late final PageController _pageController = PageController(
    initialPage: _activeTab,
  );
  final List<int> _tabReplayTokens = List<int>.filled(_tabCount, 0);

  @override
  void didUpdateWidget(GoalsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      _selectTab(widget.initialTab);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int nextIndex) {
    final clamped = nextIndex.clamp(0, _tabCount - 1);
    if (clamped == _activeTab) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _activeTab = clamped;
      _tabReplayTokens[clamped]++;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(clamped);
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(bucketItemsProvider.notifier).refresh(),
      ref.read(savingsJarsProvider.notifier).refresh(),
      ref.read(timeCapsulesProvider.notifier).refresh(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final partner = session?.partnerProfile;
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'your partner';
    final partnerPreview = partner == null
        ? null
        : ProfilePreviewData.fromUserProfile(
            partner,
            isSelf: false,
            isPartner: true,
          );
    final capsules = ref.watch(timeCapsulesProvider).asData?.value ?? const [];
    final hasReadyCapsule = capsules.any((c) => c.isReadyToUnsealAt());

    final text = Theme.of(context).textTheme;
    final parentReplayToken = CozyReplayScope.maybeOf(context) ?? 0;

    return DearlyBackground(
      ambient: true,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Couple Goals', style: text.headlineSmall),
                            const SizedBox(height: 2),
                            Text(
                              'Dreams, savings & future letters with $partnerName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (partnerPreview != null) ...[
                        const SizedBox(width: 10),
                        DearlyAvatar(
                          avatarUrl: partner?.avatarUrl,
                          size: 38,
                          profilePreview: partnerPreview,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  PastelSelector(
                    icons: const [
                      DearlyGlyph.bucket,
                      DearlyGlyph.jar,
                      DearlyGlyph.letter,
                    ],
                    labels: const ['Bucket List', 'Date Fund', 'Capsules'],
                    selectedIndex: _activeTab,
                    dots: [false, false, hasReadyCapsule],
                    onChanged: _selectTab,
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
            Expanded(
              child: SwipeSection(
                index: _activeTab,
                length: _tabCount,
                onChanged: _selectTab,
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final (index, (key, tab)) in const [
                      ('bucket', BucketListTab()),
                      ('fund', DateFundTab()),
                      ('capsules', TimeCapsulesTab()),
                    ].indexed)
                      TickerMode(
                        enabled: _activeTab == index,
                        child: CozyReplayScope(
                          token: parentReplayToken + _tabReplayTokens[index],
                          child: _KeepAliveGoalsTab(
                            storageKey: PageStorageKey('goals-tab-$key'),
                            onRefresh: _refreshAll,
                            child: tab,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeepAliveGoalsTab extends StatefulWidget {
  const _KeepAliveGoalsTab({
    required this.storageKey,
    required this.onRefresh,
    required this.child,
  });

  final PageStorageKey<String> storageKey;
  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<_KeepAliveGoalsTab> createState() => _KeepAliveGoalsTabState();
}

class _KeepAliveGoalsTabState extends State<_KeepAliveGoalsTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final palette = context.dearlyPalette;
    return RefreshIndicator(
      color: palette.primaryDeep,
      backgroundColor: palette.cardSurface,
      onRefresh: widget.onRefresh,
      child: ListView(
        key: widget.storageKey,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, 2, 20, context.bottomNavClearance),
        children: [widget.child],
      ),
    );
  }
}
