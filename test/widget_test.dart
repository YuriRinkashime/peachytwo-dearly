import 'package:dearly/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('renders Peachytwo Dearly placeholder home with v0.1.0 badge',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: DearlyApp()));
    await tester.pumpAndSettle();

    expect(find.text('Peachytwo Dearly'), findsOneWidget);
    expect(find.text('v0.1.0'), findsOneWidget);
    expect(find.text('Ready to Build'), findsOneWidget);
  });
}
