/// Date formatting helpers matching the design texts (no `intl` dependency).
class DateFormatter {
  DateFormatter._();

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// "MONDAY, MAY 26" — dashboard header.
  static String header(DateTime date) =>
      '${_weekdays[date.weekday - 1]}, ${_months[date.month - 1]} ${date.day}'
          .toUpperCase();

  /// "Sep 24, 2026".
  static String short(DateTime date) =>
      '${_months[date.month - 1].substring(0, 3)} '
      '${date.day.toString().padLeft(2, '0')}, ${date.year}';

  /// "Just now", "5 minutes ago", "2 hours ago", "Yesterday" or [short].
  static String relative(DateTime date, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final diff = current.difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} minute${diff.inMinutes == 1 ? '' : 's'} ago';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} hour${diff.inHours == 1 ? '' : 's'} ago';
    }
    if (diff.inDays < 2) return 'Yesterday';
    return short(date);
  }

  /// Strips the time part so date comparisons work by calendar day.
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
