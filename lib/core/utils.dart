import 'dart:math';

/// Small shared helpers with no Flutter dependency.
class AppUtils {
  static final Random _random = Random.secure();

  /// Time-ordered, collision-resistant local id.
  static String newId([String prefix = 'id']) {
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final rand = List.generate(6, (_) => _random.nextInt(36).toRadixString(36)).join();
    return '${prefix}_$ts$rand';
  }

  static String formatClock(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  static String formatDuration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m min';
    if (m == 0) return '$h h';
    return '$h h $m min';
  }

  static String formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  static String formatDateTime(DateTime date) {
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '${formatDate(date)} $hh:$mm';
  }

  /// CAPS achievement level (1-7) for a percentage.
  static int capsLevel(double percentage) {
    if (percentage >= 80) return 7;
    if (percentage >= 70) return 6;
    if (percentage >= 60) return 5;
    if (percentage >= 50) return 4;
    if (percentage >= 40) return 3;
    if (percentage >= 30) return 2;
    return 1;
  }

  static String capsLevelLabel(int level) {
    switch (level) {
      case 7:
        return 'Outstanding achievement';
      case 6:
        return 'Meritorious achievement';
      case 5:
        return 'Substantial achievement';
      case 4:
        return 'Adequate achievement';
      case 3:
        return 'Moderate achievement';
      case 2:
        return 'Elementary achievement';
      default:
        return 'Not achieved';
    }
  }

  static String compactNumber(num value) {
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
    return value.toStringAsFixed(value is int ? 0 : 1);
  }

  static String monthName(int month) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return names[(month - 1).clamp(0, 11)];
  }

  /// Days until the next November exam session.
  static int daysUntilNovember([DateTime? now]) {
    final today = now ?? DateTime.now();
    var target = DateTime(today.year, 11, 1);
    if (today.isAfter(target)) {
      target = DateTime(today.year + 1, 11, 1);
    }
    final start = DateTime(today.year, today.month, today.day);
    return target.difference(start).inDays;
  }
}
