import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/chat/presentation/chat_screen.dart';
import '../../features/decide/decide_screen.dart';
import '../../features/goals/goals_screen.dart';
import '../../features/home/home_shell_screen.dart';
import '../../features/home/home_tab_screen.dart';
import '../../features/home/presentation/boop_received_screen.dart';
import '../../features/memories/community_screen.dart';
import '../../features/memories/memories_screen.dart';
import '../../features/monthsary/presentation/monthsary_hub_screen.dart';
import '../../features/onboarding/presentation/couple_state_provider.dart';
import '../../features/onboarding/presentation/onboarding_wizard_screen.dart';
import '../../features/onboarding/presentation/pairing_screen.dart';
import '../../features/pet/presentation/couple_pet_screen.dart';
import '../../features/play/play_screen.dart';
import '../../features/settings/presentation/developer_feedback_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/unlink_couple_screen.dart';
import '../config/missing_config_screen.dart';
import '../config/supabase_provider.dart';
import '../theme/dearly_theme.dart';
import '../widgets/pastel_card.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final rootNavigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(debugLabel: 'dearlyRootNavigator'),
);

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterRefreshNotifier();
  ref.onDispose(notifier.dispose);

  ref.listen(supabaseConfiguredProvider, (_, _) => notifier.refresh());
  ref.listen(currentUserProvider, (_, _) => notifier.refresh());
  ref.listen(coupleSessionProvider, (_, _) => notifier.refresh());

  return GoRouter(
    navigatorKey: ref.watch(rootNavigatorKeyProvider),
    initialLocation: '/home',
    refreshListenable: notifier,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final configured = ref.read(supabaseConfiguredProvider);

      if (!configured) {
        return location == '/config' ? null : '/config';
      }

      final user = ref.read(currentUserProvider);
      if (user == null) {
        final onLoggedOutRoute =
            location == '/welcome' ||
            location == '/auth' ||
            location == '/auth/forgot-password';
        return onLoggedOutRoute ? null : '/welcome';
      }

      final sessionAsync = ref.read(coupleSessionProvider);
      if (!sessionAsync.hasValue) {
        return location == '/loading' ? null : '/loading';
      }

      final session = sessionAsync.requireValue;
      if (!session.isOnboardingCompleted) {
        return location == '/onboarding' ? null : '/onboarding';
      }

      if (!session.isPaired) {
        return location == '/pair' ? null : '/pair';
      }

      const pairedLocations = {
        '/home',
        '/decide',
        '/play',
        '/memories',
        '/community',
        '/goals',
        '/monthsary',
        '/chat',
        '/pet',
        '/boop',
        '/settings',
        '/settings/unlink',
        '/settings/developer-feedback',
      };
      if (!pairedLocations.contains(location)) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/config',
        builder: (context, state) => const MissingConfigScreen(),
      ),
      GoRoute(
        path: '/loading',
        builder: (context, state) => const _SessionLoadingScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (context, state) => AuthScreen(
          initialMode: AuthMode.fromQuery(state.uri.queryParameters['mode']),
        ),
        routes: [
          GoRoute(
            path: 'forgot-password',
            builder: (context, state) => const ForgotPasswordScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingWizardScreen(),
      ),
      GoRoute(
        path: '/pair',
        builder: (context, state) => const PairingScreen(),
      ),
      GoRoute(
        path: '/monthsary',
        builder: (context, state) => const MonthsaryHubScreen(),
      ),
      GoRoute(
        path: '/chat',
        builder: (context, state) => const CoupleChatScreen(),
      ),
      GoRoute(
        path: '/pet',
        builder: (context, state) => const CouplePetScreen(),
      ),
      GoRoute(
        path: '/community',
        builder: (context, state) => CommunityScreen(
          initialPostId: state.uri.queryParameters['postId'],
          highlightCommentId: state.uri.queryParameters['commentId'],
        ),
      ),
      GoRoute(
        path: '/boop',
        builder: (context, state) => BoopReceivedScreen(
          senderName: state.uri.queryParameters['sender'],
          message: state.uri.queryParameters['message'],
          sentAtIso: state.uri.queryParameters['sentAt'],
        ),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'unlink',
            builder: (context, state) => const UnlinkCoupleScreen(),
          ),
          GoRoute(
            path: 'developer-feedback',
            builder: (context, state) => const DeveloperFeedbackScreen(),
          ),
        ],
      ),
      StatefulShellRoute(
        builder: (_, _, shell) => shell,
        navigatorContainerBuilder: (_, shell, branches) =>
            HomeShellScreen(navigationShell: shell, branches: branches),
        branches: [
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => HomeTabScreen(
                  openPartnerNote:
                      state.uri.queryParameters['openPartnerNote'] == '1',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/decide',
                builder: (context, state) => const DecideScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/play',
                builder: (context, state) => const PlayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/memories',
                builder: (context, state) => MemoriesScreen(
                  initialPostId: state.uri.queryParameters['postId'],
                  highlightCommentId: state.uri.queryParameters['commentId'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            preload: true,
            routes: [
              GoRoute(
                path: '/goals',
                builder: (context, state) => GoalsScreen(
                  initialTab: GoalsScreen.tabIndexFromQuery(
                    state.uri.queryParameters['tab'],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _SessionLoadingScreen extends ConsumerWidget {
  const _SessionLoadingScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(coupleSessionProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: DearlyBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: PastelCard(
                  child: sessionAsync.hasError
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Icon(
                              Icons.cloud_sync_rounded,
                              size: 40,
                              color: palette.primaryDeep,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Couldn’t load your space',
                              textAlign: TextAlign.center,
                              style: text.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Check your internet connection and try again.',
                              textAlign: TextAlign.center,
                              style: text.bodyMedium,
                            ),
                            const SizedBox(height: 18),
                            FilledButton(
                              onPressed: () =>
                                  ref.invalidate(coupleSessionProvider),
                              child: const Text('Retry'),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: () => ref
                                  .read(authControllerProvider.notifier)
                                  .signOut(),
                              child: const Text('Sign Out'),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: palette.primary),
                            const SizedBox(height: 16),
                            Text(
                              'Opening your cozy space…',
                              style: text.titleMedium,
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
