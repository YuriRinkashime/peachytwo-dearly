import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/preferences/device_preferences_provider.dart';
import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/cozy_motion.dart';
import '../../core/widgets/dearly_icons.dart';
import '../../core/widgets/pastel_selector.dart';

class HomeShellScreen extends ConsumerStatefulWidget {
  const HomeShellScreen({
    super.key,
    required this.navigationShell,
    required this.branches,
  });

  final StatefulNavigationShell navigationShell;

  final List<Widget> branches;

  @override
  ConsumerState<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends ConsumerState<HomeShellScreen> {
  StatefulNavigationShell get navigationShell => widget.navigationShell;
  late final _pages = PageController(
    initialPage: navigationShell.currentIndex,
    keepPage: false,
  );
  late final List<int> _branchReplayTokens = List<int>.filled(
    widget.branches.length,
    0,
    growable: true,
  );
  bool _dragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion && _pages.hasClients && !_dragging) {
      _jumpAfterLayout(navigationShell.currentIndex);
    }
  }

  @override
  void didUpdateWidget(HomeShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    while (_branchReplayTokens.length < widget.branches.length) {
      _branchReplayTokens.add(0);
    }
    final index = navigationShell.currentIndex;
    if (index == oldWidget.navigationShell.currentIndex) return;
    _dragging = false;
    if (index >= 0 && index < _branchReplayTokens.length) {
      _branchReplayTokens[index]++;
    }
    if (!context.reduceMotion &&
        _pages.hasClients &&
        (_pages.page != index || _pages.position.isScrollingNotifier.value)) {
      _pages.animateToPage(
        index,
        duration: context.switchDuration,
        curve: const DearlySpring(),
      );
      return;
    }
    _jumpAfterLayout(index);
  }

  void _jumpAfterLayout(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_pages.hasClients ||
          navigationShell.currentIndex != index ||
          _dragging ||
          (_pages.page == index &&
              !_pages.position.isScrollingNotifier.value)) {
        return;
      }
      _pages.jumpToPage(index);
    });
  }

  // Only commit a user drag after settling. A tap from Home to Goals must
  // never navigate to the three intermediate routes while gliding past.
  bool _handleScroll(ScrollNotification event) {
    if (event.depth != 0 || event.metrics.axis != Axis.horizontal) return false;
    if (event is ScrollStartNotification && event.dragDetails != null ||
        event is ScrollUpdateNotification && event.dragDetails != null) {
      _dragging = true;
    }
    if (event is ScrollEndNotification && _dragging) {
      _dragging = false;
      final index = _pages.page!.round();
      if (index != navigationShell.currentIndex) {
        ref.read(devicePreferencesProvider.notifier).hapticSelection();
        navigationShell.goBranch(index);
      }
    }
    return false;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleScroll,
        child: RepaintBoundary(
          child: PageView(
            controller: _pages,
            physics: _TabPhysics(
              reduced: context.reduceMotion,
              ultra: context.ultraMotion,
            ),
            children: [
              for (var i = 0; i < widget.branches.length; i++)
                HeroMode(
                  enabled: i == navigationShell.currentIndex,
                  child: TickerMode(
                    enabled: i == navigationShell.currentIndex,
                    child: CozyReplayScope(
                      token: i < _branchReplayTokens.length
                          ? _branchReplayTokens[i]
                          : 0,
                      child: widget.branches[i],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: PastelSelector(
              quality: ref.watch(graphicsQualityProvider),
              pages: _pages,
              selectedIndex: navigationShell.currentIndex,
              onChanged: (index) => navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              ),
              labels: const ['Home', 'Decide', 'Play', 'Memories', 'Goals'],
              icons: const [
                DearlyGlyph.home,
                DearlyGlyph.decide,
                DearlyGlyph.play,
                DearlyGlyph.photos,
                DearlyGlyph.goals,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabPhysics extends ScrollPhysics {
  const _TabPhysics({required this.reduced, required this.ultra, super.parent});
  final bool reduced;
  final bool ultra;

  // Scrollable otherwise retains its original physics when only the tier
  // changes. Keep the branch navigators mounted while replacing the spring.
  @override
  bool shouldUpdate(covariant _TabPhysics old) =>
      reduced != old.reduced || ultra != old.ultra || super.shouldUpdate(old);

  @override
  _TabPhysics applyTo(ScrollPhysics? ancestor) => _TabPhysics(
    reduced: reduced,
    ultra: ultra,
    parent: buildParent(ancestor),
  );

  @override
  SpringDescription get spring => reduced
      ? SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 1),
        )
      : ultra
      ? SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 380),
          bounce: .16,
        )
      : SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 280),
          bounce: .08,
        );
}
