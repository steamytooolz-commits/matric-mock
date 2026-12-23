import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matric_mock/core/theme.dart';
import 'package:matric_mock/data/settings.dart';
import 'package:matric_mock/state/providers.dart';
import 'package:matric_mock/ui/screens/onboarding_screen.dart';
import 'package:matric_mock/ui/widgets/common.dart';

void main() {
  testWidgets('onboarding shows the brand and the consent choices', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preloadedSettingsProvider.overrideWithValue(AppSettings()),
        ],
        child: MaterialApp(theme: buildAppTheme(), home: const OnboardingScreen()),
      ),
    );
    expect(find.text('Matric Mock'), findsWidgets);
    expect(find.text('Integrity monitoring during exams'), findsOneWidget);
    expect(find.text('Optional front-camera presence check'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });

  testWidgets('onboarding blocks continue without consent', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preloadedSettingsProvider.overrideWithValue(AppSettings()),
        ],
        child: MaterialApp(theme: buildAppTheme(), home: const OnboardingScreen()),
      ),
    );
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Accept the integrity notice to continue.'), findsOneWidget);
  });

  testWidgets('progress ring renders its value', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: Center(child: ProgressRing(value: 0.42, size: 80)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('42%'), findsOneWidget);
  });
}
