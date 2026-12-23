import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/couple_repository.dart';
import '../domain/couple_models.dart';

class OnboardingDraft {
  const OnboardingDraft({
    this.coupleType = CoupleType.dating,
    this.anniversaryDate,
  });

  final CoupleType coupleType;
  final DateTime? anniversaryDate;

  OnboardingDraft copyWith({
    CoupleType? coupleType,
    DateTime? anniversaryDate,
    bool clearAnniversary = false,
  }) {
    return OnboardingDraft(
      coupleType: coupleType ?? this.coupleType,
      anniversaryDate: clearAnniversary
          ? null
          : (anniversaryDate ?? this.anniversaryDate),
    );
  }
}

class OnboardingDraftController extends Notifier<OnboardingDraft> {
  @override
  OnboardingDraft build() => const OnboardingDraft();

  void setCoupleType(CoupleType type) {
    state = state.copyWith(coupleType: type);
  }

  void setAnniversaryDate(DateTime? date) {
    state = date == null
        ? state.copyWith(clearAnniversary: true)
        : state.copyWith(anniversaryDate: date);
  }
}

final onboardingDraftProvider =
    NotifierProvider<OnboardingDraftController, OnboardingDraft>(
      OnboardingDraftController.new,
    );

class CoupleSessionController extends AsyncNotifier<CoupleSessionState> {
  @override
  Future<CoupleSessionState> build() async {
    final user = ref.watch(currentUserProvider);
    final repo = ref.watch(coupleRepositoryProvider);

    if (user == null || repo == null) {
      return const CoupleSessionState();
    }

    final session = await repo.fetchSessionState(user.id);
    if (session.profile != null) {
      Future.microtask(() {
        ref
            .read(themeControllerProvider.notifier)
            .setThemeById(session.profile!.themeId);
      });
    }
    return session;
  }

  Future<void> refresh() async {
    final user = ref.read(currentUserProvider);
    final repo = ref.read(coupleRepositoryProvider);
    if (user == null || repo == null) {
      state = const AsyncData(CoupleSessionState());
      return;
    }

    final updated = await AsyncValue.guard(
      () => repo.fetchSessionState(user.id),
    );
    state = updated;
    final profile = updated.asData?.value.profile;
    if (profile != null) {
      ref.read(themeControllerProvider.notifier).setThemeById(profile.themeId);
    }
  }

  Future<void> completeOnboarding({
    required String nickname,
    required String avatarUrl,
    DateTime? birthday,
    required DearlyThemeId themeId,
    required CoupleType coupleType,
    DateTime? anniversaryDate,
  }) async {
    final user = ref.read(currentUserProvider);
    final repo = ref.read(coupleRepositoryProvider);
    if (user == null || repo == null) {
      throw StateError('You must be signed in to complete setup.');
    }

    ref.read(onboardingDraftProvider.notifier)
      ..setCoupleType(coupleType)
      ..setAnniversaryDate(anniversaryDate);

    final updatedProfile = await repo.saveOnboardingProfile(
      userId: user.id,
      nickname: nickname,
      avatarUrl: avatarUrl,
      birthday: birthday,
      themeId: themeId,
    );

    ref.read(themeControllerProvider.notifier).setTheme(themeId);

    final current = state.asData?.value ?? const CoupleSessionState();
    state = AsyncData(current.copyWith(profile: updatedProfile));
  }

  Future<void> updateTheme(DearlyThemeId themeId) async {
    ref.read(themeControllerProvider.notifier).setTheme(themeId);
    final user = ref.read(currentUserProvider);
    final repo = ref.read(coupleRepositoryProvider);
    if (user == null || repo == null) return;

    final updatedProfile = await repo.updateTheme(
      userId: user.id,
      themeId: themeId,
    );
    final current = state.asData?.value ?? const CoupleSessionState();
    state = AsyncData(current.copyWith(profile: updatedProfile));
  }

  Future<void> updateProfileDetails({
    required String nickname,
    required String avatarUrl,
    DateTime? birthday,
  }) async {
    final user = ref.read(currentUserProvider);
    final repo = ref.read(coupleRepositoryProvider);
    if (user == null || repo == null) {
      throw StateError('You must be signed in to update your profile.');
    }

    final updatedProfile = await repo.updateProfileDetails(
      userId: user.id,
      nickname: nickname,
      avatarUrl: avatarUrl,
      birthday: birthday,
    );
    final current = state.asData?.value ?? const CoupleSessionState();
    state = AsyncData(current.copyWith(profile: updatedProfile));
  }

  Future<CoupleSpace> updateCoupleDetails({
    required CoupleType coupleType,
    DateTime? anniversaryDate,
  }) async {
    final repo = ref.read(coupleRepositoryProvider);
    if (repo == null) {
      throw StateError('Supabase is not configured.');
    }

    final updatedCouple = await repo.updateCoupleDetails(
      coupleType: coupleType,
      anniversaryDate: anniversaryDate,
    );
    final current = state.asData?.value ?? const CoupleSessionState();
    state = AsyncData(current.copyWith(couple: updatedCouple));
    return updatedCouple;
  }

  Future<CoupleSpace> createCoupleSpace({
    required CoupleType coupleType,
    DateTime? anniversaryDate,
  }) async {
    final repo = ref.read(coupleRepositoryProvider);
    if (repo == null) {
      throw StateError('Supabase is not configured.');
    }

    final couple = await repo.createCoupleSpace(
      coupleType: coupleType,
      anniversaryDate: anniversaryDate,
    );

    final current = state.asData?.value ?? const CoupleSessionState();
    state = AsyncData(
      current.copyWith(
        profile: current.profile?.copyWith(coupleId: couple.id),
        couple: couple,
      ),
    );
    return couple;
  }

  Future<CoupleSpace> pairWithInviteCode(String code) async {
    final repo = ref.read(coupleRepositoryProvider);
    if (repo == null) {
      throw StateError('Supabase is not configured.');
    }

    final couple = await repo.pairWithInviteCode(code);
    await refresh();
    return couple;
  }

  /// The confirmation RPC has already removed the space. Avoid a second
  /// network round trip that could leave a closed space on screen offline.
  void completeUnlink(String coupleId) {
    final current = state.asData?.value;
    if (current == null || current.couple?.id != coupleId) return;
    state = AsyncData(
      CoupleSessionState(
        profile: current.profile?.copyWith(clearCoupleId: true),
      ),
    );
  }

  Future<void> handleRealtimeCoupleUpdate(CoupleSpace updated) async {
    final current = state.asData?.value ?? const CoupleSessionState();
    state = AsyncData(
      current.copyWith(
        profile: current.profile?.copyWith(coupleId: updated.id),
        couple: updated,
      ),
    );
    if (updated.isPaired) {
      await refresh();
    }
  }
}

final coupleSessionProvider =
    AsyncNotifierProvider<CoupleSessionController, CoupleSessionState>(
      CoupleSessionController.new,
    );
