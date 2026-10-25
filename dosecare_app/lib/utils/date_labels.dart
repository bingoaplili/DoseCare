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

  /// "2026-10-25" - the format the backend expects for dates.
  static String apiDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Parses "2026-10-25" (or a full ISO timestamp) into a local calendar date.
  static DateTime parseApiDate(String text) {
    final parsed = DateTime.parse(text.length > 10 ? text.substring(0, 10) : text);
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// "08:00" -> "8:00 AM", "21:30" -> "9:30 PM".
  static String time12(String hhmm) {
    final parts = hhmm.split(':');
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return clock12(hour, minute);
  }

  static String clock12(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return '$h:${minute.toString().padLeft(2, '0')} $period';
  }

  /// Short weekday name: 0 = Monday ... 6 = Sunday.
  static String weekdayShort(int index) => _days[index].substring(0, 3);
}
