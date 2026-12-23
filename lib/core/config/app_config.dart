import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

@immutable
class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
  });

  const AppConfig.empty()
    : supabaseUrl = '',
      supabasePublishableKey = '';

  final String supabaseUrl;
  final String supabasePublishableKey;

  bool get hasSupabaseUrl => supabaseUrl.trim().isNotEmpty;
  bool get hasSupabasePublishableKey =>
      supabasePublishableKey.trim().isNotEmpty;

  bool get isConfigured => hasSupabaseUrl && hasSupabasePublishableKey;

  static const String _envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envSupabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static Future<AppConfig> load({bool allowDotEnvFallback = kDebugMode}) async {
    var url = _envSupabaseUrl.trim();
    var publishableKey = _envSupabasePublishableKey.trim();

    if ((url.isEmpty || publishableKey.isEmpty) && allowDotEnvFallback) {
      try {
        await dotenv.load(fileName: '.env', isOptional: true);
        if (dotenv.isInitialized) {
          if (url.isEmpty) {
            url = (dotenv.maybeGet('SUPABASE_URL') ?? '').trim();
          }
          if (publishableKey.isEmpty) {
            publishableKey =
                (dotenv.maybeGet('SUPABASE_PUBLISHABLE_KEY') ?? '').trim();
          }
        }
      } catch (_) {
        // Ignore missing or unreadable .env during debug runs; the UI handles
        // unconfigured runtime state gracefully.
      }
    }

    return AppConfig(
      supabaseUrl: url,
      supabasePublishableKey: publishableKey,
    );
  }
}
