import 'package:dearly/core/config/app_config.dart';
import 'package:dearly/core/config/supabase_provider.dart';
import 'package:dearly/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'shows friendly Cloud Setup Needed screen when Supabase config is missing',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(const AppConfig.empty()),
            supabaseInitializedProvider.overrideWithValue(false),
          ],
          child: const DearlyApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cloud Setup Needed'), findsOneWidget);
      expect(find.text('SUPABASE_URL'), findsOneWidget);
      expect(find.text('SUPABASE_PUBLISHABLE_KEY'), findsOneWidget);
    },
  );
}
