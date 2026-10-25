/// Small date helpers (no extra packages needed).
class DateLabels {
  DateLabels._();

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday'
  ];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  static const _fullMonths = [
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

  static String greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  /// e.g. "Friday, Oct 2"
  static String today(DateTime now) =>
      '${_days[now.weekday - 1]}, ${_months[now.month - 1]} ${now.day}';

  /// "Today", "Yesterday", or "Fri, Oct 2".
  static String dayHeading(DateTime date, DateTime now) {
    final a = DateTime(date.year, date.month, date.day);
    final b = DateTime(now.year, now.month, now.day);
    final diff = b.difference(a).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${_days[date.weekday - 1].substring(0, 3)}, ${_months[date.month - 1]} ${date.day}';
  }

  /// e.g. "Oct 2, 2026"
  static String shortDate(DateTime d) =>
      '${_months[d.month - 1]} ${d.day}, ${d.year}';

  /// e.g. "October 2026"
  static String monthYear(DateTime d) =>
      '${_fullMonths[d.month - 1]} ${d.year}';

  /// e.g. "M", "T"
  static String weekdayInitial(DateTime d) => _days[d.weekday - 1][0];
}
