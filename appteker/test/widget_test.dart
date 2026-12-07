import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aheeapp/app/app.dart';
import 'package:aheeapp/features/settings/presentation/providers/settings_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('MyApp builds with the Arabic locale and the main layout', (tester) async {
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    // The bottom navigation bar of the main layout is rendered.
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('المرضى'), findsOneWidget);
    expect(find.text('التنبيهات'), findsOneWidget);
    expect(find.text('الإعدادات'), findsOneWidget);
  });
}
