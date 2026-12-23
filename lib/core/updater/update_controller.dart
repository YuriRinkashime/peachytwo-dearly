import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'update_service.dart';
import 'update_sheet.dart';

const String kFallbackVersion = '0.3.0';

final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    if (info.version.isNotEmpty) {
      return info.version;
    }
  } catch (_) {
    // Fallback when platform channel is unavailable (e.g., widget tests).
  }
  return kFallbackVersion;
});

@immutable
class UpdateCheckState {
  const UpdateCheckState({
    this.isChecking = false,
    this.isManualChecking = false,
    this.hasCheckedOnLaunch = false,
  });

  final bool isChecking;
  final bool isManualChecking;
  final bool hasCheckedOnLaunch;

  UpdateCheckState copyWith({
    bool? isChecking,
    bool? isManualChecking,
    bool? hasCheckedOnLaunch,
  }) {
    return UpdateCheckState(
      isChecking: isChecking ?? this.isChecking,
      isManualChecking: isManualChecking ?? this.isManualChecking,
      hasCheckedOnLaunch: hasCheckedOnLaunch ?? this.hasCheckedOnLaunch,
    );
  }
}

class UpdateController extends Notifier<UpdateCheckState> {
  bool _disposed = false;
  bool _launchTriggered = false;
  bool _sheetOpen = false;
  bool _wantsManualFeedback = false;
  BuildContext? Function()? _manualContextResolver;
  Future<void>? _inFlight;
  AppUpdate? _pendingUpdate;

  @override
  UpdateCheckState build() {
    _disposed = false;
    _launchTriggered = false;
    _sheetOpen = false;
    _wantsManualFeedback = false;
    _manualContextResolver = null;
    _inFlight = null;
    _pendingUpdate = null;
    ref.onDispose(() {
      _disposed = true;
      _manualContextResolver = null;
      _pendingUpdate = null;
    });
    return const UpdateCheckState();
  }

  /// Runs a silent update check once per app session using the root navigator context.
  Future<void> checkOnLaunch(
    BuildContext? Function() resolveContext, {
    bool Function()? isTransientRoute,
  }) {
    if (_launchTriggered) return _inFlight ?? Future<void>.value();
    _launchTriggered = true;
    state = state.copyWith(hasCheckedOnLaunch: true);
    return _runCheck(
      manual: false,
      resolveContext: resolveContext,
      isTransientRoute: isTransientRoute,
    );
  }

  /// Presents a deferred launch update once the app leaves a transient route like `/loading`.
  Future<void> presentPendingUpdateIfReady(
    BuildContext? Function() resolveContext, {
    bool Function()? isTransientRoute,
  }) async {
    if (_disposed || _sheetOpen || _pendingUpdate == null) return;
    if (isTransientRoute?.call() ?? false) return;

    await WidgetsBinding.instance.endOfFrame;
    if (_disposed || _sheetOpen || _pendingUpdate == null) return;
    if (isTransientRoute?.call() ?? false) return;

    final context = resolveContext();
    if (context == null || !context.mounted) return;

    final update = _pendingUpdate!;
    _pendingUpdate = null;
    await _showSheet(context, update);
  }

  /// Triggers a user-initiated update check with SnackBar feedback if up to date or offline.
  Future<void> checkManually(BuildContext context) {
    return _runCheck(
      manual: true,
      resolveContext: () => context.mounted ? context : null,
    );
  }

  Future<void> _runCheck({
    required bool manual,
    required BuildContext? Function() resolveContext,
    bool Function()? isTransientRoute,
  }) {
    if (manual) {
      _wantsManualFeedback = true;
      _manualContextResolver = resolveContext;
      if (!_disposed) {
        state = state.copyWith(isManualChecking: true);
      }
    }
    if (_inFlight != null) return _inFlight!;

    final future = _execute(
      resolveContext,
      isTransientRoute: isTransientRoute,
    );
    _inFlight = future;
    return future;
  }

  Future<void> _execute(
    BuildContext? Function() resolveLaunchContext, {
    bool Function()? isTransientRoute,
  }) async {
    if (!_disposed) {
      state = state.copyWith(isChecking: true);
    }

    AppUpdate? update;
    var message = 'You’re all caught up! No new release is available yet.';
    try {
      update = await ref.read(updateServiceProvider).checkForUpdate();
    } catch (_) {
      message = 'Couldn’t check for updates. Please try again in a bit.';
    }

    if (_disposed) {
      _inFlight = null;
      return;
    }

    final showFeedback = _wantsManualFeedback;
    final manualResolver = _manualContextResolver;

    _wantsManualFeedback = false;
    _manualContextResolver = null;
    _inFlight = null;

    state = state.copyWith(isChecking: false, isManualChecking: false);

    if (update != null) {
      if (!showFeedback) {
        await WidgetsBinding.instance.endOfFrame;
        if (_disposed) return;
        if (isTransientRoute?.call() ?? false) {
          _pendingUpdate = update;
          return;
        }
      }
      final targetContext = manualResolver?.call() ?? resolveLaunchContext();
      if (targetContext == null || !targetContext.mounted) {
        if (!showFeedback) _pendingUpdate = update;
        return;
      }
      _pendingUpdate = null;
      await _showSheet(targetContext, update);
    } else if (showFeedback) {
      final targetContext = manualResolver?.call() ?? resolveLaunchContext();
      if (targetContext == null || !targetContext.mounted) return;
      ScaffoldMessenger.maybeOf(targetContext)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _showSheet(BuildContext context, AppUpdate update) async {
    if (_sheetOpen || !context.mounted) return;
    _sheetOpen = true;
    try {
      await UpdateSheet.show(context, update);
    } finally {
      _sheetOpen = false;
    }
  }
}

final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateCheckState>(UpdateController.new);
