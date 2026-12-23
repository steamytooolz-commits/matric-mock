import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'state/providers.dart';
import 'ui/screens/onboarding_screen.dart';
import 'ui/screens/root_shell.dart';

class MatricMockApp extends ConsumerWidget {
  const MatricMockApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp(
      title: 'Matric Mock',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: settings.onboardingComplete
          ? const RootShell()
          : const OnboardingScreen(),
    );
  }
}
