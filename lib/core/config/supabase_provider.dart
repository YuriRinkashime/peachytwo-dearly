import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_config.dart';

final appConfigProvider = Provider<AppConfig>((ref) => const AppConfig.empty());

final supabaseInitializedProvider = Provider<bool>((ref) => false);

final supabaseConfiguredProvider = Provider<bool>((ref) {
  final config = ref.watch(appConfigProvider);
  final initialized = ref.watch(supabaseInitializedProvider);
  return config.isConfigured && initialized;
});

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  final ready = ref.watch(supabaseConfiguredProvider);
  if (!ready) return null;
  return Supabase.instance.client;
});

Future<bool> initializeSupabaseIfConfigured(AppConfig config) async {
  if (!config.isConfigured) return false;
  await Supabase.initialize(
    url: config.normalizedSupabaseUrl,
    publishableKey: config.supabasePublishableKey,
  );
  return true;
}
