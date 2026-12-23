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

  String get normalizedSupabaseUrl => normalizeSupabaseUrl(supabaseUrl);

  bool get hasSupabaseUrl => normalizedSupabaseUrl.isNotEmpty;
  bool get hasSupabasePublishableKey =>
      supabasePublishableKey.trim().isNotEmpty;

  bool get isConfigured => hasSupabaseUrl && hasSupabasePublishableKey;

  /// Normalizes a Supabase project URL to `scheme://host[:port]`, stripping
  /// trailing slashes and accidental API path suffixes such as `/rest/v1` or
  /// `/auth/v1`.
  static String normalizeSupabaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';

    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      final isDefaultPort =
          (uri.scheme == 'https' && uri.port == 443) ||
          (uri.scheme == 'http' && uri.port == 80);
      final normalized = Uri(
        scheme: uri.scheme,
        host: uri.host,
        port: uri.hasPort && !isDefaultPort ? uri.port : null,
      );
      return normalized.toString();
    }

    var fallback = trimmed.replaceAll(RegExp(r'/+$'), '');
    fallback = fallback.replaceFirst(
      RegExp(r'/(rest|auth)/v1$', caseSensitive: false),
      '',
    );
    return fallback.replaceAll(RegExp(r'/+$'), '');
  }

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
      supabaseUrl: normalizeSupabaseUrl(url),
      supabasePublishableKey: publishableKey,
    );
  }
}
