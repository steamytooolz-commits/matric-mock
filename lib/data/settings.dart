import 'dart:convert';

import 'database.dart';
import 'models.dart';

const int kAiBudgetDefaultMinutes = 23;
const List<int> kAiBudgetOptions = [8, 15, 23, 45];
const int _aiBudgetVersion = 2;

int _normalizeAiBudgetMinutes(int minutes) {
  for (final option in kAiBudgetOptions) {
    if (minutes <= option) return option;
  }
  return kAiBudgetOptions.last;
}

int _migrateAiBudgetMinutes(int minutes) {
  if (minutes <= 5) return 8;
  if (minutes <= 10) return 15;
  if (minutes <= 15) return 23;
  if (minutes <= 30) return 45;
  return _normalizeAiBudgetMinutes(minutes);
}

/// Proctoring strictness levels.
enum Strictness { relaxed, standard, strict }

Strictness strictnessFrom(String? value) {
  switch (value) {
    case 'relaxed':
      return Strictness.relaxed;
    case 'strict':
      return Strictness.strict;
    default:
      return Strictness.standard;
  }
}

/// Web search providers available to the AI roles.
enum WebSearchProvider { duckduckgo, wikipedia }

WebSearchProvider webSearchProviderFrom(String? value) {
  switch ((value ?? '').toLowerCase()) {
    case 'wikipedia':
      return WebSearchProvider.wikipedia;
    default:
      return WebSearchProvider.duckduckgo;
  }
}

String webSearchProviderName(WebSearchProvider value) {
  switch (value) {
    case WebSearchProvider.wikipedia:
      return 'wikipedia';
    case WebSearchProvider.duckduckgo:
      return 'duckduckgo';
  }
}

class ProctorSettings {
  ProctorSettings({
    this.strictness = Strictness.standard,
    this.warningsEnabled = true,
    this.autoSubmitEnabled = false,
    this.autoSubmitThreshold = 85,
    this.detectors = const {
      'lifecycle': true,
      'screenOff': true,
      'splitScreen': true,
      'pip': true,
      'overlay': true,
      'displayChange': true,
      'rotation': true,
      'keyboard': false,
      'paste': true,
      'multiTouch': true,
      'volume': true,
      'screenshot': true,
      'debugger': true,
      'root': true,
      'presence': false,
    },
    this.presenceConsent = false,
    this.aiProctorEnabled = true,
    this.aiProctorStrictness = ProctorAiStrictness.normal,
  });

  Strictness strictness;
  bool warningsEnabled;
  bool autoSubmitEnabled;
  int autoSubmitThreshold;
  Map<String, bool> detectors;
  bool presenceConsent;

  /// Run the AI proctor on every finished exam session.
  bool aiProctorEnabled;

  /// How much evidence the AI proctor needs before it fails a session.
  ProctorAiStrictness aiProctorStrictness;

  bool enabled(String key) => detectors[key] ?? false;

  double get riskMultiplier {
    switch (strictness) {
      case Strictness.relaxed:
        return 0.7;
      case Strictness.strict:
        return 1.4;
      case Strictness.standard:
        return 1.0;
    }
  }

  ProctorSettings copy() => ProctorSettings(
        strictness: strictness,
        warningsEnabled: warningsEnabled,
        autoSubmitEnabled: autoSubmitEnabled,
        autoSubmitThreshold: autoSubmitThreshold,
        detectors: Map<String, bool>.from(detectors),
        presenceConsent: presenceConsent,
        aiProctorEnabled: aiProctorEnabled,
        aiProctorStrictness: aiProctorStrictness,
      );

  Map<String, dynamic> toJson() => {
        'strictness': strictness.name,
        'warningsEnabled': warningsEnabled,
        'autoSubmitEnabled': autoSubmitEnabled,
        'autoSubmitThreshold': autoSubmitThreshold,
        'detectors': detectors,
        'presenceConsent': presenceConsent,
        'aiProctorEnabled': aiProctorEnabled,
        'aiProctorStrictness': aiProctorStrictness.name,
      };

  factory ProctorSettings.fromJson(Map<String, dynamic> map) {
    final defaults = ProctorSettings();
    final rawDetectors = (map['detectors'] as Map?)?.cast<String, dynamic>() ?? const {};
    final detectors = Map<String, bool>.from(defaults.detectors);
    rawDetectors.forEach((key, value) {
      detectors[key] = value == true;
    });
    return ProctorSettings(
      strictness: strictnessFrom(map['strictness']?.toString()),
      warningsEnabled: map['warningsEnabled'] is bool ? map['warningsEnabled'] as bool : true,
      autoSubmitEnabled: map['autoSubmitEnabled'] == true,
      autoSubmitThreshold: map['autoSubmitThreshold'] is num
          ? (map['autoSubmitThreshold'] as num).round().clamp(40, 100)
          : 85,
      detectors: detectors,
      presenceConsent: map['presenceConsent'] == true,
      aiProctorEnabled:
          map['aiProctorEnabled'] is bool ? map['aiProctorEnabled'] as bool : true,
      aiProctorStrictness:
          proctorAiStrictnessFrom(map['aiProctorStrictness']?.toString()),
    );
  }
}

class AppSettings {
  AppSettings({
    this.onboardingComplete = false,
    this.learnerName = '',
    this.grade = '12',
    this.baseUrl = 'https://g4f.space/v1',
    this.apiKey = '',
    this.setterModel = 'gpt-4o-mini',
    this.reviewerModel = 'gpt-4o-mini',
    this.liveModel = 'gpt-4o-mini',
    this.markerModel = 'gpt-4o-mini',
    this.proctorModel = 'gpt-4o-mini',
    this.aiModels = const [],
    this.extraTimeMinutes = 0,
    this.aiMasterEnabled = false,
    this.autoReview = true,
    this.autoMark = false,
    this.aiBudgetMinutes = kAiBudgetDefaultMinutes,
    this.webSearchEnabled = false,
    this.webSearchProvider = WebSearchProvider.duckduckgo,
    this.dailyGoal = 3,
    ProctorSettings? proctoring,
  }) : proctoring = proctoring ?? ProctorSettings();

  bool onboardingComplete;
  String learnerName;
  String grade;
  String baseUrl;
  String apiKey;
  String setterModel;
  String reviewerModel;
  String liveModel;
  String markerModel;
  String proctorModel;
  List<String> aiModels;
  int extraTimeMinutes;
  bool aiMasterEnabled;
  bool autoReview;
  bool autoMark;
  int aiBudgetMinutes;
  bool webSearchEnabled;
  WebSearchProvider webSearchProvider;
  int dailyGoal;
  ProctorSettings proctoring;

  bool get aiReady =>
      aiMasterEnabled && baseUrl.trim().isNotEmpty && setterModel.trim().isNotEmpty;

  bool get aiConfigured => baseUrl.trim().isNotEmpty;

  /// A key is optional: keyless endpoints such as g4f.space accept a placeholder.
  bool get needsApiKey => apiKey.trim().isEmpty;

  AppSettings copy() => AppSettings(
        onboardingComplete: onboardingComplete,
        learnerName: learnerName,
        grade: grade,
        baseUrl: baseUrl,
        apiKey: apiKey,
        setterModel: setterModel,
        reviewerModel: reviewerModel,
        liveModel: liveModel,
        markerModel: markerModel,
        proctorModel: proctorModel,
        aiModels: List<String>.from(aiModels),
        extraTimeMinutes: extraTimeMinutes,
        aiMasterEnabled: aiMasterEnabled,
        autoReview: autoReview,
        autoMark: autoMark,
        aiBudgetMinutes: aiBudgetMinutes,
        webSearchEnabled: webSearchEnabled,
        webSearchProvider: webSearchProvider,
        dailyGoal: dailyGoal,
        proctoring: proctoring.copy(),
      );

  Map<String, dynamic> toJson() => {
        'onboardingComplete': onboardingComplete,
        'learnerName': learnerName,
        'grade': grade,
        'baseUrl': baseUrl,
        'apiKey': apiKey,
        'setterModel': setterModel,
        'reviewerModel': reviewerModel,
        'liveModel': liveModel,
        'markerModel': markerModel,
        'proctorModel': proctorModel,
        'aiModels': aiModels,
        'extraTimeMinutes': extraTimeMinutes,
        'aiMasterEnabled': aiMasterEnabled,
        'autoReview': autoReview,
        'autoMark': autoMark,
        'aiBudgetMinutes': aiBudgetMinutes,
        'aiBudgetVersion': _aiBudgetVersion,
        'webSearchEnabled': webSearchEnabled,
        'webSearchProvider': webSearchProviderName(webSearchProvider),
        'dailyGoal': dailyGoal,
        'proctoring': proctoring.toJson(),
      };

  factory AppSettings.fromJson(Map<String, dynamic> map) {
    final rawBudget = map['aiBudgetMinutes'];
    final budgetVersion = (map['aiBudgetVersion'] as num?)?.toInt() ?? 1;
    var budgetMinutes = kAiBudgetDefaultMinutes;
    if (rawBudget is num) {
      final value = rawBudget.round();
      budgetMinutes = budgetVersion < _aiBudgetVersion
          ? _migrateAiBudgetMinutes(value)
          : _normalizeAiBudgetMinutes(value);
    }
    return AppSettings(
        onboardingComplete: map['onboardingComplete'] == true,
        learnerName: (map['learnerName'] ?? '').toString(),
        grade: (map['grade'] ?? '12').toString(),
        baseUrl: (map['baseUrl'] ?? 'https://g4f.space/v1').toString(),
        apiKey: (map['apiKey'] ?? '').toString(),
        setterModel: (map['setterModel'] ?? 'gpt-4o-mini').toString(),
        reviewerModel: (map['reviewerModel'] ?? 'gpt-4o-mini').toString(),
        liveModel: (map['liveModel'] ?? 'gpt-4o-mini').toString(),
        markerModel: (map['markerModel'] ?? 'gpt-4o-mini').toString(),
        proctorModel: (map['proctorModel'] ?? 'gpt-4o-mini').toString(),
        aiModels: ((map['aiModels'] ?? const []) as List).map((e) => e.toString()).toList(),
        extraTimeMinutes: map['extraTimeMinutes'] is num
            ? (map['extraTimeMinutes'] as num).round().clamp(0, 120)
            : 0,
        aiMasterEnabled: map['aiMasterEnabled'] == true,
        autoReview: map['autoReview'] is bool ? map['autoReview'] as bool : true,
        autoMark: map['autoMark'] == true,
        aiBudgetMinutes: budgetMinutes,
        webSearchEnabled: map['webSearchEnabled'] == true,
        webSearchProvider: webSearchProviderFrom(map['webSearchProvider']?.toString()),
        dailyGoal: map['dailyGoal'] is num
            ? (map['dailyGoal'] as num).round().clamp(1, 12)
            : 3,
        proctoring: map['proctoring'] is Map
            ? ProctorSettings.fromJson((map['proctoring'] as Map).cast<String, dynamic>())
            : null,
      );
  }
}

/// Reads and writes settings in SQLite. One JSON row keeps it simple.
class SettingsStore {
  SettingsStore(this._db);

  final AppDatabase _db;

  static const _key = 'app_settings_v1';

  Future<AppSettings> load() async {
    final raw = await _db.getSetting(_key);
    if (raw is Map) {
      try {
        return AppSettings.fromJson(raw.cast<String, dynamic>());
      } catch (_) {
        return AppSettings();
      }
    }
    return AppSettings();
  }

  Future<void> save(AppSettings settings) async {
    await _db.setSetting(_key, jsonDecode(jsonEncode(settings.toJson())));
  }
}
