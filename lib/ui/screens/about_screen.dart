import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../data/caps_data.dart';
import '../widgets/common.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const repoUrl = 'https://github.com/steamytooolz-commits/matric-mock';
  static const apkUrl =
      'https://github.com/steamytooolz-commits/matric-mock/releases/latest/download/app-release.apk';

  Future<void> _open(BuildContext context, String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [AppColors.english, AppColors.mathsLit],
                  ),
                ),
                child: const Icon(Icons.school, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 13),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Matric Mock',
                        style: TextStyle(
                            fontSize: 21, fontWeight: FontWeight.w800)),
                    Text('Version 1.0.0 (build 1)',
                        style: TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Matric Mock is an offline practice app for South African Grade 12 learners. '
            'It gives you full mock papers in the official CAPS structure, a timed exam '
            'engine, marking guidelines, topic drills and on-device integrity monitoring.',
            style: TextStyle(fontSize: 12.5, height: 1.55, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 18),
          const SectionHeader('The paper structures used'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...CapsData.subjects.expand((subject) => [
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 4),
                        child: Text(subject.name,
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ),
                      ...subject.papers.map((p) => Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 3),
                            child: Text(
                              '${p.label}: ${p.totalMarks} marks, '
                              '${p.durationMinutes ~/ 60} h'
                              '${p.durationMinutes % 60 == 0 ? '' : ' ${p.durationMinutes % 60} min'}'
                              '${p.isPractical ? ' (practical)' : ''}',
                              style: const TextStyle(
                                  fontSize: 11.5, color: AppColors.textSecondary),
                            ),
                          )),
                    ]),
                const SizedBox(height: 8),
                Text(
                  'Tourism and Consumer Studies each have one written paper of 200 marks '
                  'and 3 hours. Their practical component is the PAT, shown here as Paper 2.',
                  style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary.withValues(alpha: 0.9),
                      height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader('AI and privacy'),
          AppCard(
            child: Text(
              'The app never ships with an API key. You can add any OpenAI-compatible '
              'endpoint in Settings. AI is only used when you ask for it: to set papers, '
              'to moderate them, to mark open answers, and for short live risk notes. '
              'Everything else - storage, marking estimates, proctoring and PDFs - runs '
              'on this device.',
              style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary.withValues(alpha: 0.95),
                  height: 1.5),
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.code, color: AppColors.textSecondary),
            title: const Text('Source code', style: TextStyle(fontSize: 13)),
            subtitle: const Text(repoUrl,
                style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
            onTap: () => _open(context, repoUrl),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.android, color: AppColors.textSecondary),
            title: const Text('Download the latest APK',
                style: TextStyle(fontSize: 13)),
            subtitle: const Text(apkUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
            onTap: () => _open(context, apkUrl),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined,
                color: AppColors.textSecondary),
            title: const Text('Licences', style: TextStyle(fontSize: 13)),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Matric Mock',
              applicationVersion: '1.0.0',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Matric Mock is an independent study tool. It is not affiliated with, '
            'endorsed by or approved by the Department of Basic Education or Umalusi. '
            'Practice results are not official results.',
            style: TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary.withValues(alpha: 0.9),
                height: 1.45),
          ),
        ],
      ),
    );
  }
}
