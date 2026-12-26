import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/ai_client.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/settings.dart';
import '../../services/integrity_engine.dart';
import '../../services/native_security.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';
import 'about_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _name;
  late final TextEditingController _baseUrl;
  late final TextEditingController _apiKey;
  late final TextEditingController _setter;
  late final TextEditingController _reviewer;
  late final TextEditingController _live;
  late final TextEditingController _marker;
  late final TextEditingController _proctor;
  List<String> _models = [];
  bool _loadingModels = false;
  bool _saving = false;
  bool _ignoringBattery = true;

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider);
    _name = TextEditingController(text: s.learnerName);
    _baseUrl = TextEditingController(text: s.baseUrl);
    _apiKey = TextEditingController(text: s.apiKey);
    _setter = TextEditingController(text: s.setterModel);
    _reviewer = TextEditingController(text: s.reviewerModel);
    _live = TextEditingController(text: s.liveModel);
    _marker = TextEditingController(text: s.markerModel);
    _proctor = TextEditingController(text: s.proctorModel);
    _models = List<String>.from(s.aiModels);
    _refreshBatteryStatus();
  }

  Future<void> _refreshBatteryStatus() async {
    final ignoring = await NativeSecurity.isIgnoringBatteryOptimizations();
    if (mounted) setState(() => _ignoringBattery = ignoring);
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _apiKey.dispose();
    _setter.dispose();
    _reviewer.dispose();
    _live.dispose();
    _marker.dispose();
    _proctor.dispose();
    super.dispose();
  }

  Future<void> _saveProfileAndAi() async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsProvider.notifier).update((s) {
        s.learnerName = _name.text.trim();
        s.baseUrl = _baseUrl.text.trim();
        s.apiKey = _apiKey.text.trim();
        s.setterModel = _setter.text.trim();
        s.reviewerModel = _reviewer.text.trim();
        s.liveModel = _live.text.trim();
        s.markerModel = _marker.text.trim();
        s.proctorModel = _proctor.text.trim();
        s.aiModels = List<String>.from(_models);
      });
      if (mounted) showSnack(context, 'Settings saved.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _loadModels() async {
    setState(() => _loadingModels = true);
    final client = AiClient(baseUrl: _baseUrl.text.trim(), apiKey: _apiKey.text.trim());
    try {
      final models = await client.listModels();
      if (!mounted) return;
      setState(() => _models = models);
      showSnack(context, '${models.length} models loaded from the endpoint.');
    } on AiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      client.close();
      if (mounted) setState(() => _loadingModels = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _saveProfileAndAi,
            child: Text(_saving ? 'Saving...' : 'Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 34),
        children: [
          const SectionHeader('Learner', subtitle: 'Used on PDFs and results'),
          AppCard(
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Name (optional)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: settings.grade,
                        decoration: const InputDecoration(labelText: 'Grade'),
                        items: const [
                          DropdownMenuItem(value: '11', child: Text('Grade 11')),
                          DropdownMenuItem(value: '12', child: Text('Grade 12')),
                        ],
                        onChanged: (v) =>
                            controller.update((s) => s.grade = v ?? '12'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Extra time: ${settings.extraTimeMinutes} min',
                              style: const TextStyle(fontSize: 11.5)),
                          Slider(
                            value: settings.extraTimeMinutes.toDouble().clamp(0, 30),
                            min: 0,
                            max: 30,
                            divisions: 6,
                            label: '${settings.extraTimeMinutes} min',
                            onChanged: (v) => controller.update(
                                (s) => s.extraTimeMinutes = (v / 5).round() * 5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Text(
                  'Extra time is for concessions. It is added to timed exams only.',
                  style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                ),
                const Divider(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Daily goal: ${settings.dailyGoal} '
                              'activit${settings.dailyGoal == 1 ? 'y' : 'ies'}',
                              style: const TextStyle(fontSize: 12)),
                          const SizedBox(height: 2),
                          const Text(
                            'Counts finished exams, topic drills and revision checks each day.',
                            style: TextStyle(
                                fontSize: 10.5, color: AppColors.textSecondary, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 112,
                      child: Slider(
                        value: settings.dailyGoal.toDouble().clamp(1, 10),
                        min: 1,
                        max: 10,
                        divisions: 9,
                        label: '${settings.dailyGoal}',
                        onChanged: (v) =>
                            controller.update((s) => s.dailyGoal = v.round()),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader('AI endpoint',
              subtitle: 'Any OpenAI-compatible API. No key is stored in the app build.'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.aiMasterEnabled,
                  onChanged: (v) => controller.update((s) => s.aiMasterEnabled = v),
                  title: const Text('Enable AI features',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Paper setting, moderation, AI marking and live notes',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ),
                const Divider(height: 18),
                TextField(
                  controller: _baseUrl,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Base URL',
                    hintText: 'https://g4f.space/v1',
                    helperText: 'Examples: https://api.openai.com/v1, https://g4f.space/v1',
                    helperStyle: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _apiKey,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'API key',
                    hintText: 'Optional for keyless endpoints',
                    helperText: 'Leave empty for keyless endpoints such as g4f.space.',
                    helperStyle: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _loadingModels ? null : _loadModels,
                    icon: _loadingModels
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.cloud_download_outlined, size: 17),
                    label: Text(_loadingModels ? 'Loading models...' : 'Test and load models'),
                  ),
                ),
                const SizedBox(height: 12),
                _modelField('Exam Setter model', _setter, _models),
                const SizedBox(height: 10),
                _modelField('Reviewer / Moderator model', _reviewer, _models),
                const SizedBox(height: 10),
                _modelField('Live Exam Moderator model (cheap)', _live, _models),
                const SizedBox(height: 10),
                _modelField('AI Marker model', _marker, _models),
                const SizedBox(height: 10),
                _modelField('AI Proctor model', _proctor, _models),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.autoReview,
                  onChanged: (v) => controller.update((s) => s.autoReview = v),
                  title: const Text('Auto-moderate generated papers',
                      style: TextStyle(fontSize: 13)),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: settings.aiBudgetMinutes,
                  decoration: const InputDecoration(
                    labelText: 'AI time budget per paper',
                    helperText: 'The setter and reviewer share this deadline. When it '
                        'ends, the run keeps what arrived and says what is missing.',
                    helperStyle:
                        TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                  items: kAiBudgetOptions
                      .map((m) => DropdownMenuItem(
                            value: m,
                            child: Text(m == kAiBudgetDefaultMinutes
                                ? '$m minutes (default)'
                                : '$m minutes'),
                          ))
                      .toList(),
                  onChanged: (v) => controller
                      .update((s) => s.aiBudgetMinutes = v ?? kAiBudgetDefaultMinutes),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Each role can use a different model. A paper is only marked approved '
                  'after the Reviewer passes it.',
                  style: TextStyle(
                      fontSize: 10.5, color: AppColors.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader('Web search',
              subtitle: 'Optional browsing for AI roles when the endpoint supports tools.'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.webSearchEnabled,
                  onChanged: (v) => controller.update((s) => s.webSearchEnabled = v),
                  title: const Text('Enable AI web search',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                      'Setters, reviewers, moderators, markers and the proctor may search the web.',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<WebSearchProvider>(
                  initialValue: settings.webSearchProvider,
                  decoration: const InputDecoration(labelText: 'Search provider'),
                  items: const [
                    DropdownMenuItem(
                        value: WebSearchProvider.duckduckgo, child: Text('DuckDuckGo')),
                    DropdownMenuItem(
                        value: WebSearchProvider.wikipedia, child: Text('Wikipedia')),
                  ],
                  onChanged: (v) => controller.update(
                      (s) => s.webSearchProvider = v ?? WebSearchProvider.duckduckgo),
                ),
                const SizedBox(height: 6),
                const Text(
                  'If the model or endpoint does not support tools, the app sends a note in '
                  'the prompt and keeps working.',
                  style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader('Proctoring',
              subtitle: 'Runs on the device. Works with no internet and no AI.'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Strictness',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                SegmentedButton<Strictness>(
                  segments: const [
                    ButtonSegment(value: Strictness.relaxed, label: Text('Relaxed')),
                    ButtonSegment(value: Strictness.standard, label: Text('Standard')),
                    ButtonSegment(value: Strictness.strict, label: Text('Strict')),
                  ],
                  selected: {settings.proctoring.strictness},
                  onSelectionChanged: (values) => controller
                      .update((s) => s.proctoring.strictness = values.first),
                ),
                const SizedBox(height: 6),
                Text(
                  'Relaxed adds 70% risk, standard 100% and strict 140%. '
                  'Warnings start at 30 and 60 risk points.',
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColors.textSecondary, height: 1.4),
                ),
                const Divider(height: 22),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.proctoring.aiProctorEnabled,
                  onChanged: (v) =>
                      controller.update((s) => s.proctoring.aiProctorEnabled = v),
                  title: const Text('AI proctor after each paper',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text(
                      'Sends the full session log, answers and score to the AI proctor. '
                      'The proctor can fail a student who passed.',
                      style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                ),
                const SizedBox(height: 6),
                const Text('AI proctor strictness (evidence needed to fail)',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                SegmentedButton<ProctorAiStrictness>(
                  segments: const [
                    ButtonSegment(
                        value: ProctorAiStrictness.lenient, label: Text('Lenient')),
                    ButtonSegment(
                        value: ProctorAiStrictness.normal, label: Text('Normal')),
                    ButtonSegment(
                        value: ProctorAiStrictness.strict, label: Text('Strict')),
                  ],
                  selected: {settings.proctoring.aiProctorStrictness},
                  onSelectionChanged: (values) => controller.update(
                      (s) => s.proctoring.aiProctorStrictness = values.first),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Lenient fails only on strong, clear evidence. Normal fails on a clear '
                  'cheating pattern or one strong signal. Strict fails on any credible '
                  'cheating signal. A proctor fail cannot be overridden by the score.',
                  style: TextStyle(
                      fontSize: 10.5, color: AppColors.textSecondary, height: 1.4),
                ),
                const Divider(height: 22),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.proctoring.warningsEnabled,
                  onChanged: (v) =>
                      controller.update((s) => s.proctoring.warningsEnabled = v),
                  title: const Text('Show escalating warnings',
                      style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Warning, then final warning',
                      style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.proctoring.autoSubmitEnabled,
                  onChanged: (v) =>
                      controller.update((s) => s.proctoring.autoSubmitEnabled = v),
                  title: const Text('Auto-submit at the risk limit',
                      style: TextStyle(fontSize: 13)),
                ),
                if (settings.proctoring.autoSubmitEnabled) ...[
                  Text('Auto-submit threshold: ${settings.proctoring.autoSubmitThreshold}',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary)),
                  Slider(
                    value: settings.proctoring.autoSubmitThreshold.toDouble(),
                    min: 40,
                    max: 100,
                    divisions: 12,
                    label: '${settings.proctoring.autoSubmitThreshold}',
                    onChanged: (v) => controller.update((s) =>
                        s.proctoring.autoSubmitThreshold = ((v / 5).round() * 5).clamp(40, 100)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            child: Column(
              children: IntegrityEngine.detectors
                  .where((d) =>
                      settings.proctoring.detectors.containsKey(d.key) ||
                      d.key == 'presence')
                  .map((d) {
                final isPresence = d.key == 'presence';
                final key = isPresence ? 'presence' : d.key;
                final value = settings.proctoring.enabled(key);
                return SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: value,
                  onChanged: (v) => controller.update((s) {
                    s.proctoring.detectors[key] = v;
                    if (isPresence) s.proctoring.presenceConsent = v;
                  }),
                  title: Text(isPresence ? 'Front-camera presence check (optional)' : d.label,
                      style: const TextStyle(fontSize: 12.5)),
                  subtitle: Text(
                    isPresence
                        ? 'A low-resolution photo every 25 s is checked for no face or '
                            'multiple faces with ML Kit, on the device. Photos are deleted '
                            'at once. Consent can be withdrawn here.'
                        : d.description,
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader('Exam background',
              subtitle: 'Keeps a timed exam running while the screen is off'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'A timed exam keeps a notification and a wake lock so the timer and '
                  'proctoring stay accurate in the background. Allow Matric Mock to ignore '
                  'battery optimisation so Android does not stop it.',
                  style: TextStyle(
                      fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await NativeSecurity.requestBatteryExemption();
                      await _refreshBatteryStatus();
                    },
                    icon: const Icon(Icons.battery_saver_outlined, size: 17),
                    label: Text(_ignoringBattery
                        ? 'Battery exemption active'
                        : 'Allow background running'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader('Data'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.info_outline, color: AppColors.textSecondary),
                  title: const Text('About Matric Mock', style: TextStyle(fontSize: 13)),
                  trailing:
                      const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  ),
                ),
                const Divider(height: 1),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.storage_outlined, color: AppColors.textSecondary),
                  title: Text('Local storage only', style: TextStyle(fontSize: 13)),
                  subtitle: Text(
                    'Papers, attempts and integrity events are kept in a SQLite database '
                    'on this phone.',
                    style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _modelField(
      String label, TextEditingController controller, List<String> models) {
    if (models.isEmpty) {
      return TextField(
        controller: controller,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: label,
          helperText: 'Load models to pick from a list, or type a model name.',
          helperStyle: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      );
    }
    final current = models.contains(controller.text) ? controller.text : null;
    return DropdownButtonFormField<String>(
      initialValue: current,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        if (current == null && controller.text.trim().isNotEmpty)
          DropdownMenuItem(value: controller.text, child: Text(controller.text)),
        ...models.map((m) => DropdownMenuItem(
              value: m,
              child: Text(m, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
            )),
      ],
      onChanged: (v) {
        if (v != null) controller.text = v;
      },
    );
  }
}
