import 'dart:math';

import '../data/models.dart';

class BadgeInfo {
  const BadgeInfo({
    required this.id,
    required this.title,
    required this.description,
    required this.unlocked,
    this.icon = 'star',
  });

  final String id;
  final String title;
  final String description;
  final bool unlocked;
  final String icon;
}

class LearnerStats {
  const LearnerStats({
    required this.xp,
    required this.level,
    required this.xpIntoLevel,
    required this.xpForNextLevel,
    required this.streakDays,
    required this.examsDone,
    required this.average,
    required this.badges,
    required this.totalMinutes,
  });

  final int xp;
  final int level;
  final int xpIntoLevel;
  final int xpForNextLevel;
  final int streakDays;
  final int examsDone;
  final double average;
  final List<BadgeInfo> badges;
  final int totalMinutes;

  int get unlockedBadges => badges.where((b) => b.unlocked).length;
}

/// XP, levels, streaks and badges, all computed from local attempts.
class Gamification {
  Gamification._();

  static const xpPerLevel = 500;

  static int xpForAttempt(ExamAttempt attempt) {
    if (!attempt.submitted) return 0;
    final base = attempt.mode == ExamMode.exam ? 40 : 12;
    final scoreXp = (attempt.percentage * 0.9).round();
    final streakBonus = attempt.percentage >= 80 ? 25 : 0;
    return base + scoreXp + streakBonus;
  }

  static int xpForAttempts(Iterable<ExamAttempt> attempts) =>
      attempts.where((a) => a.submitted).fold(0, (sum, a) => sum + xpForAttempt(a));

  static int levelForXp(int xp) => (xp ~/ xpPerLevel) + 1;

  static int xpIntoLevel(int xp) => xp % xpPerLevel;

  /// Consecutive days with a submitted attempt, ending today or yesterday.
  static int streak(List<ExamAttempt> attempts, {DateTime? now}) {
    final dates = <DateTime>{};
    for (final a in attempts.where((a) => a.submitted)) {
      final stamp = a.submittedAtMs ?? a.startedAtMs;
      if (stamp <= 0) continue;
      final d = DateTime.fromMillisecondsSinceEpoch(stamp);
      dates.add(DateTime(d.year, d.month, d.day));
    }
    if (dates.isEmpty) return 0;
    final today = now ?? DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);
    var cursor = startOfToday;
    if (!dates.contains(cursor)) {
      final yesterday = startOfToday.subtract(const Duration(days: 1));
      if (!dates.contains(yesterday)) return 0;
      cursor = yesterday;
    }
    var streak = 0;
    while (dates.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static LearnerStats stats(List<ExamAttempt> allAttempts) {
    final submitted = allAttempts.where((a) => a.submitted).toList();
    final xp = xpForAttempts(submitted);
    final examAttempts = submitted.where((a) => a.mode == ExamMode.exam).toList();
    final avg = submitted.isEmpty
        ? 0.0
        : submitted.map((a) => a.percentage).reduce((a, b) => a + b) / submitted.length;
    final minutes = submitted.fold<int>(0, (sum, a) => sum + (a.timeUsedSeconds ~/ 60));
    final streakDays = streak(submitted);
    return LearnerStats(
      xp: xp,
      level: levelForXp(xp),
      xpIntoLevel: xpIntoLevel(xp),
      xpForNextLevel: xpPerLevel,
      streakDays: streakDays,
      examsDone: examAttempts.length,
      average: avg,
      badges: badges(submitted, avg, streakDays),
      totalMinutes: minutes,
    );
  }

  static List<BadgeInfo> badges(List<ExamAttempt> submitted, double average, int streakDays) {
    final examCount = submitted.where((a) => a.mode == ExamMode.exam).length;
    final subjects = submitted.map((a) => a.subjectId).toSet();
    final best = submitted.isEmpty ? 0.0 : submitted.map((a) => a.percentage).reduce(max);
    final early = submitted.any((a) {
      final d = DateTime.fromMillisecondsSinceEpoch(a.startedAtMs);
      return d.hour < 7;
    });
    final night = submitted.any((a) {
      final d = DateTime.fromMillisecondsSinceEpoch(a.startedAtMs);
      return d.hour >= 22;
    });
    return [
      BadgeInfo(
        id: 'first_exam',
        title: 'First paper',
        description: 'Finish your first mock exam.',
        unlocked: examCount >= 1,
        icon: 'flag',
      ),
      BadgeInfo(
        id: 'five_exams',
        title: 'Five down',
        description: 'Finish five mock exams.',
        unlocked: examCount >= 5,
        icon: 'layers',
      ),
      BadgeInfo(
        id: 'ten_exams',
        title: 'Exam machine',
        description: 'Finish ten mock exams.',
        unlocked: examCount >= 10,
        icon: 'bolt',
      ),
      BadgeInfo(
        id: 'high_score',
        title: 'Distinction',
        description: 'Score 80% or more in a paper.',
        unlocked: best >= 80,
        icon: 'trophy',
      ),
      BadgeInfo(
        id: 'all_subjects',
        title: 'All-rounder',
        description: 'Practise all four subjects.',
        unlocked: subjects.length >= 4,
        icon: 'grid',
      ),
      BadgeInfo(
        id: 'streak_3',
        title: 'On a roll',
        description: 'Practise three days in a row.',
        unlocked: streakDays >= 3,
        icon: 'flame',
      ),
      BadgeInfo(
        id: 'streak_7',
        title: 'Week warrior',
        description: 'Practise seven days in a row.',
        unlocked: streakDays >= 7,
        icon: 'fire',
      ),
      BadgeInfo(
        id: 'early_bird',
        title: 'Early bird',
        description: 'Start a paper before 07:00.',
        unlocked: early,
        icon: 'sun',
      ),
      BadgeInfo(
        id: 'night_owl',
        title: 'Night owl',
        description: 'Start a paper after 22:00.',
        unlocked: night,
        icon: 'moon',
      ),
      BadgeInfo(
        id: 'average_60',
        title: 'Above average',
        description: 'Keep an average of 60% or more.',
        unlocked: submitted.length >= 3 && average >= 60,
        icon: 'chart',
      ),
    ];
  }

  /// Strengths and weak topics from a marked attempt.
  static ({List<String> strengths, List<String> weaknesses}) topicFeedback(
      Paper paper, ExamAttempt attempt) {
    final topicMarks = <String, List<double>>{};
    for (final q in paper.allQuestions) {
      final answer = attempt.answers[q.id];
      if (answer?.awardedMarks == null) continue;
      final key = q.memo.topic.isEmpty ? 'General' : q.memo.topic;
      topicMarks.putIfAbsent(key, () => [0, 0]);
      topicMarks[key]![0] += answer!.awardedMarks!;
      topicMarks[key]![1] += q.marks;
    }
    final strengths = <String>[];
    final weaknesses = <String>[];
    final entries = topicMarks.entries
        .where((e) => e.value[1] > 0)
        .map((e) => MapEntry(e.key, e.value[0] / e.value[1]))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final e in entries) {
      if (e.value >= 0.7) strengths.add(e.key);
      if (e.value < 0.5) weaknesses.add(e.key);
    }
    return (strengths: strengths.take(4).toList(), weaknesses: weaknesses.take(4).toList());
  }
}
