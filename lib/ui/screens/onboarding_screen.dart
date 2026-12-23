import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../state/providers.dart';
import '../helpers.dart';
import '../widgets/common.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  String _grade = '12';
  bool _monitoringConsent = false;
  bool _cameraConsent = false;
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (!_monitoringConsent) {
      showSnack(context, 'Please accept the integrity monitoring notice to continue.',
          error: true);
      return;
    }
    final controller = ref.read(settingsProvider.notifier);
    await controller.update((settings) {
      settings.proctoring.presenceConsent = _cameraConsent;
      settings.proctoring.detectors['presence'] = _cameraConsent;
    });
    await controller.completeOnboarding(
      learnerName: _nameController.text,
      grade: _grade,
    );
    if (mounted) ref.invalidate(dashboardProvider);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _welcomePage(),
                  _profilePage(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  Row(
                    children: List.generate(2, (i) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(right: 6),
                        width: i == _page ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: i == _page ? AppColors.info : AppColors.stroke,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  if (_page == 0)
                    FilledButton(
                      onPressed: () {
                        if (!_monitoringConsent) {
                          showSnack(context,
                              'Accept the integrity notice to continue.', error: true);
                          return;
                        }
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        );
                      },
                      child: const Text('Continue'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _finish,
                      icon: const Icon(Icons.rocket_launch_outlined, size: 18),
                      label: const Text('Start studying'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _welcomePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [AppColors.english, AppColors.mathsLit],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(Icons.school_outlined, color: Colors.white, size: 32),
          ),
          const SizedBox(height: 22),
          const Text('Matric Mock',
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
          const SizedBox(height: 8),
          const Text(
            'Practise the real November exams. Full papers, official mark totals, '
            'timed sessions, marking guidelines and integrity monitoring.',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                colors: [Color(0xFF1B2A4A), Color(0xFF101A26)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: AppColors.english.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                _Feature(
                  icon: Icons.timer_outlined,
                  label: 'Timed exams',
                  color: AppColors.english,
                ),
                _Feature(
                  icon: Icons.fact_check_outlined,
                  label: 'Real memos',
                  color: AppColors.mathsLit,
                ),
                _Feature(
                  icon: Icons.shield_outlined,
                  label: 'Integrity',
                  color: AppColors.tourism,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('How your data works',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          _bullet('Everything stays on this phone. No account, no cloud database.'),
          _bullet('AI papers are optional and only use the endpoint you enter in Settings.'),
          _bullet('Exam monitoring runs on the device and works fully offline.'),
          const SizedBox(height: 18),
          const Text('Consent',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          AppCard(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                CheckboxListTile(
                  value: _monitoringConsent,
                  onChanged: (v) => setState(() => _monitoringConsent = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.info,
                  title: const Text('Integrity monitoring during exams',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                    'Screenshots are blocked. App switching, overlays, multi-window, '
                    'paste attempts, extra fingers and volume keys are logged locally. '
                    'These events create an integrity report.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                  ),
                ),
                const Divider(),
                CheckboxListTile(
                  value: _cameraConsent,
                  onChanged: (v) => setState(() => _cameraConsent = v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.mathsLit,
                  title: const Text('Optional front-camera presence check',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  subtitle: const Text(
                    'Off by default. When on, a low-resolution photo is checked every '
                    '25 seconds for "no face" or "multiple faces". Photos are analysed '
                    'on the device with ML Kit and deleted immediately.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'You can change every detector in Settings, including during setup.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _profilePage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 30, 22, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Your learner profile',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          const SizedBox(height: 6),
          const Text('Used on your PDFs and results. It never leaves the phone.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          const SizedBox(height: 24),
          const Text('Your name (optional)',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'e.g. Thandi Nkosi'),
          ),
          const SizedBox(height: 18),
          const Text('Grade', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _grade,
            items: const [
              DropdownMenuItem(value: '11', child: Text('Grade 11')),
              DropdownMenuItem(value: '12', child: Text('Grade 12')),
            ],
            onChanged: (v) => setState(() => _grade = v ?? '12'),
          ),
          const SizedBox(height: 22),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome, size: 18, color: AppColors.mathsLit),
                    const SizedBox(width: 8),
                    const Text('AI is optional',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'The four built-in papers work right away, with no key. In Settings you '
                  'can add any OpenAI-compatible endpoint (base URL, key and models) to '
                  'generate fresh papers, moderate them and mark open answers. '
                  'Keyless endpoints such as g4f.space/v1 also work.',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary.withValues(alpha: 0.95),
                      height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'By starting you agree that exam sessions are monitored on this device for '
            'integrity. You can pause monitoring only outside exam mode.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle_outline, size: 16, color: AppColors.success),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.textSecondary, height: 1.45)),
          ),
        ],
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(height: 7),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
