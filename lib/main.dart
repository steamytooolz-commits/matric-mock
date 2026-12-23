import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'data/database.dart';
import 'data/sample_papers.dart';
import 'data/settings.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0B0F14),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final db = AppDatabase.instance;
  await db.init();

  // Seed built-in samples once, so the app works with no AI key.
  try {
    for (final paper in buildSamplePapers()) {
      final existing = await db.paper(paper.id);
      if (existing == null) await db.savePaper(paper);
    }
  } catch (error, stack) {
    debugPrint('Sample seeding failed: $error\n$stack');
  }

  final settings = await SettingsStore(db).load();

  runApp(
    ProviderScope(
      overrides: [preloadedSettingsProvider.overrideWithValue(settings)],
      child: const MatricMockApp(),
    ),
  );
}
