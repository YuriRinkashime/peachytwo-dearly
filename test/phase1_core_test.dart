import 'package:dearly/core/config/app_config.dart';
import 'package:dearly/core/config/supabase_provider.dart';
import 'package:dearly/core/theme/dearly_theme.dart';
import 'package:dearly/features/onboarding/domain/couple_models.dart';
import 'package:dearly/features/onboarding/domain/invite_code_validator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Theme switching', () {
    test('DearlyThemeId.fromId maps all 4 ids and defaults safely', () {
      expect(
        DearlyThemeId.fromId('strawberry_milk'),
        DearlyThemeId.strawberryMilk,
      );
      expect(DearlyThemeId.fromId('matcha_cream'), DearlyThemeId.matchaCream);
      expect(
        DearlyThemeId.fromId('midnight_lavender'),
        DearlyThemeId.midnightLavender,
      );
      expect(DearlyThemeId.fromId('warm_peach'), DearlyThemeId.warmPeach);
      expect(DearlyThemeId.fromId('unknown_id'), DearlyThemeId.strawberryMilk);
      expect(DearlyThemeId.fromId(null), DearlyThemeId.strawberryMilk);
    });

    testWidgets('ThemeController applies each palette to the app', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: Consumer(
            builder: (context, ref, _) => MaterialApp(
              theme: ref.watch(themeControllerProvider).toThemeData(),
              home: const Scaffold(),
            ),
          ),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      ThemeData appliedTheme() =>
          Theme.of(tester.element(find.byType(Scaffold)));

      expect(
        container.read(themeControllerProvider),
        DearlyThemeId.strawberryMilk,
      );
      expect(
        appliedTheme().scaffoldBackgroundColor,
        DearlyPalette.strawberryMilk.background,
      );

      container
          .read(themeControllerProvider.notifier)
          .setTheme(DearlyThemeId.matchaCream);
      await tester.pumpAndSettle();
      expect(
        container.read(themeControllerProvider),
        DearlyThemeId.matchaCream,
      );
      expect(appliedTheme().brightness, Brightness.light);
      expect(
        appliedTheme().scaffoldBackgroundColor,
        DearlyPalette.matchaCream.background,
      );

      container
          .read(themeControllerProvider.notifier)
          .setThemeById('midnight_lavender');
      await tester.pumpAndSettle();
      final darkTheme = appliedTheme();
      expect(
        container.read(themeControllerProvider),
        DearlyThemeId.midnightLavender,
      );
      expect(darkTheme.brightness, Brightness.dark);
      expect(
        darkTheme.extension<DearlyPalette>()?.primary,
        DearlyPalette.midnightLavender.primary,
      );

      container
          .read(themeControllerProvider.notifier)
          .setTheme(DearlyThemeId.warmPeach);
      await tester.pumpAndSettle();
      expect(
        appliedTheme().scaffoldBackgroundColor,
        DearlyPalette.warmPeach.background,
      );
    });
  });

  group('CoupleType enum mapping & models', () {
    test('maps every Postgres check value round-trip', () {
      final expected = {
        'long_distance': CoupleType.longDistance,
        'dating': CoupleType.dating,
        'living_together': CoupleType.livingTogether,
        'engaged_married': CoupleType.engagedMarried,
      };

      for (final entry in expected.entries) {
        expect(CoupleType.tryFromDbValue(entry.key), entry.value);
        expect(CoupleType.fromDbValue(entry.key), entry.value);
        expect(entry.value.dbValue, entry.key);
      }

      expect(CoupleType.tryFromDbValue('invalid'), isNull);
      expect(CoupleType.tryFromDbValue(null), isNull);
      expect(CoupleType.fromDbValue('invalid'), CoupleType.dating);
    });

    test('CoupleSpace parses JSON, pairing state, and partner lookup', () {
      final unpaired = CoupleSpace.fromJson({
        'id': 'couple-1',
        'partner_a_id': 'user-a',
        'partner_b_id': null,
        'couple_type': 'long_distance',
        'anniversary_date': '2025-02-14',
        'invite_code': 'K7M9PQ',
        'invite_expires_at': DateTime.now()
            .toUtc()
            .add(const Duration(hours: 23))
            .toIso8601String(),
        'paired_at': null,
      });

      expect(unpaired.isPaired, isFalse);
      expect(unpaired.isInviteExpired, isFalse);
      expect(unpaired.coupleType, CoupleType.longDistance);
      expect(unpaired.partnerIdFor('user-a'), isNull);

      final paired = CoupleSpace.fromJson({
        'id': 'couple-1',
        'partner_a_id': 'user-a',
        'partner_b_id': 'user-b',
        'couple_type': 'engaged_married',
        'anniversary_date': null,
        'invite_code': null,
        'invite_expires_at': null,
        'paired_at': DateTime.now().toUtc().toIso8601String(),
      });

      expect(paired.isPaired, isTrue);
      expect(paired.coupleType, CoupleType.engagedMarried);
      expect(paired.partnerIdFor('user-a'), 'user-b');
      expect(paired.partnerIdFor('user-b'), 'user-a');
      expect(paired.partnerIdFor('other'), isNull);
    });
  });

  group('InviteCodeValidator', () {
    test('normalizes whitespace, hyphens, and lowercase', () {
      expect(InviteCodeValidator.normalize(' k7m-9pq '), 'K7M9PQ');
      expect(InviteCodeValidator.isValid('k7m 9pq'), isTrue);
      expect(InviteCodeValidator.validate('AB23CD'), isNull);
    });

    test('rejects empty and wrong length codes', () {
      expect(InviteCodeValidator.validate(''), isNotNull);
      expect(InviteCodeValidator.validate('   '), isNotNull);
      expect(InviteCodeValidator.validate('ABC23'), isNotNull);
      expect(InviteCodeValidator.validate('ABC2345'), isNotNull);
    });

    test('rejects confusing characters 0, O, 1, I', () {
      expect(InviteCodeValidator.isValid('A0BC23'), isFalse);
      expect(InviteCodeValidator.isValid('AOBC23'), isFalse);
      expect(InviteCodeValidator.isValid('A1BC23'), isFalse);
      expect(InviteCodeValidator.isValid('AIBC23'), isFalse);
      expect(InviteCodeValidator.validate('A0BC23'), contains('0, O, 1, or I'));
    });

    test('rejects non-alphanumeric symbols', () {
      expect(InviteCodeValidator.isValid('AB@23#'), isFalse);
      expect(InviteCodeValidator.validate('AB_234'), isNotNull);
    });
  });

  group('AppConfig', () {
    test(
      'reports configured only when both url and publishable key are set',
      () {
        expect(const AppConfig.empty().isConfigured, isFalse);
        expect(
          const AppConfig(
            supabaseUrl: 'https://demo.supabase.co',
            supabasePublishableKey: '',
          ).isConfigured,
          isFalse,
        );
        expect(
          const AppConfig(
            supabaseUrl: 'https://demo.supabase.co',
            supabasePublishableKey: 'sb_publishable_test',
          ).isConfigured,
          isTrue,
        );
      },
    );

    test('supabaseClientProvider returns null safely when unconfigured', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(supabaseConfiguredProvider), isFalse);
      expect(container.read(supabaseClientProvider), isNull);
    });
  });
}
