import 'package:dearly/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig.normalizeSupabaseUrl', () {
    test('keeps clean base URLs unchanged', () {
      expect(
        AppConfig.normalizeSupabaseUrl('https://demo.supabase.co'),
        'https://demo.supabase.co',
      );
      expect(
        AppConfig.normalizeSupabaseUrl('http://127.0.0.1:54321'),
        'http://127.0.0.1:54321',
      );
      expect(
        AppConfig.normalizeSupabaseUrl('https://custom.example.com:8443'),
        'https://custom.example.com:8443',
      );
    });

    test('strips trailing slashes and surrounding whitespace', () {
      expect(
        AppConfig.normalizeSupabaseUrl('  https://demo.supabase.co/  '),
        'https://demo.supabase.co',
      );
      expect(
        AppConfig.normalizeSupabaseUrl('https://demo.supabase.co///'),
        'https://demo.supabase.co',
      );
      expect(
        AppConfig.normalizeSupabaseUrl('http://localhost:54321/'),
        'http://localhost:54321',
      );
    });

    test('strips accidental /rest/v1 and /auth/v1 path suffixes', () {
      expect(
        AppConfig.normalizeSupabaseUrl('https://demo.supabase.co/rest/v1'),
        'https://demo.supabase.co',
      );
      expect(
        AppConfig.normalizeSupabaseUrl('https://demo.supabase.co/rest/v1/'),
        'https://demo.supabase.co',
      );
      expect(
        AppConfig.normalizeSupabaseUrl('https://demo.supabase.co/auth/v1'),
        'https://demo.supabase.co',
      );
      expect(
        AppConfig.normalizeSupabaseUrl('https://demo.supabase.co/auth/v1/'),
        'https://demo.supabase.co',
      );
      expect(
        AppConfig.normalizeSupabaseUrl(
          'http://127.0.0.1:54321/rest/v1?apikey=abc#top',
        ),
        'http://127.0.0.1:54321',
      );
    });

    test('handles empty values and default ports cleanly', () {
      expect(AppConfig.normalizeSupabaseUrl(''), '');
      expect(AppConfig.normalizeSupabaseUrl('   '), '');
      expect(
        AppConfig.normalizeSupabaseUrl('https://demo.supabase.co:443/rest/v1'),
        'https://demo.supabase.co',
      );
      expect(
        AppConfig.normalizeSupabaseUrl('http://demo.local:80/auth/v1'),
        'http://demo.local',
      );
    });

    test('AppConfig.normalizedSupabaseUrl exposes normalized value', () {
      const config = AppConfig(
        supabaseUrl: 'https://demo.supabase.co/rest/v1/',
        supabasePublishableKey: 'sb_publishable_key',
      );
      expect(config.normalizedSupabaseUrl, 'https://demo.supabase.co');
      expect(config.isConfigured, isTrue);
    });
  });
}
