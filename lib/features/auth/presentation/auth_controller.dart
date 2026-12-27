import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/auth_repository.dart';

final authUserStreamProvider = StreamProvider<User?>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  if (repo == null) return Stream<User?>.value(null);

  return (() async* {
    yield repo.currentUser;
    await for (final event in repo.onAuthStateChange) {
      yield event.session?.user;
    }
  })();
});

final currentUserProvider = Provider<User?>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  final asyncUser = ref.watch(authUserStreamProvider);
  return asyncUser.maybeWhen(
    data: (user) => user,
    orElse: () => repo?.currentUser,
  );
});

class AuthController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    if (repo == null) {
      state = AsyncError(
        StateError('Supabase is not configured yet.'),
        StackTrace.current,
      );
      return false;
    }

    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repo.signIn(email: email, password: password);
    });
    return !state.hasError;
  }

  /// Returns `true` if the user is signed in immediately, or `false` if email
  /// confirmation is required before signing in (or if an error occurred).
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    if (repo == null) {
      state = AsyncError(
        StateError('Supabase is not configured yet.'),
        StackTrace.current,
      );
      return SignUpOutcome.failed;
    }

    AuthResponse? response;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      response = await repo.signUp(email: email, password: password);
    });

    if (state.hasError) return SignUpOutcome.failed;
    if (response?.session != null) return SignUpOutcome.signedIn;
    return SignUpOutcome.confirmationRequired;
  }

  Future<bool> sendPasswordResetEmail(String email) async {
    final repo = ref.read(authRepositoryProvider);
    if (repo == null) {
      state = AsyncError(
        StateError('Supabase is not configured yet.'),
        StackTrace.current,
      );
      return false;
    }

    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repo.sendPasswordResetEmail(email);
    });
    return !state.hasError;
  }

  Future<void> signOut() async {
    final repo = ref.read(authRepositoryProvider);
    if (repo == null) return;

    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repo.signOut();
    });
  }

  Future<bool> deleteAccount() async {
    final repo = ref.read(authRepositoryProvider);
    if (repo == null) {
      state = AsyncError(
        StateError('Supabase is not configured yet.'),
        StackTrace.current,
      );
      return false;
    }

    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await repo.deleteMyAccount();
    });
    return !state.hasError;
  }

  void clearError() {
    if (state.hasError) {
      state = const AsyncData(null);
    }
  }
}

enum SignUpOutcome { signedIn, confirmationRequired, failed }

final authControllerProvider = AsyncNotifierProvider<AuthController, void>(
  AuthController.new,
);

String friendlyAuthError(Object error) {
  if (error is AuthException) {
    final lower = error.message.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'That email or password doesn’t match. Please try again.';
    }
    if (lower.contains('already registered') ||
        lower.contains('user already exists')) {
      return 'An account with this email already exists. Try signing in instead.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Please check your inbox and confirm your email before signing in.';
    }
    if (lower.contains('password')) {
      return 'Please use a stronger password (at least 6 characters).';
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'Too many attempts right now. Wait a moment and try again.';
    }
    return error.message;
  }
  return 'Something went wrong talking to the cloud. Check your connection and try again.';
}
