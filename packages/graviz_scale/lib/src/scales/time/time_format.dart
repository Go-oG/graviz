final _tokens = RegExp(r'YYYY|MMMM|MMM|MM|M|EEE|DD|HH|hh|mm|ss|SSS|A');

/// 使用简单掩码格式化时间
String formatDate(DateTime d, String mask) {
  const months = [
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
    'Dec',
  ];
  const longMonths = [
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
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  String two(int v) => v.toString().padLeft(2, '0');
  String three(int v) => v.toString().padLeft(3, '0');
  return mask.replaceAllMapped(
    _tokens,
    (match) => switch (match[0]) {
      'YYYY' => d.year.toString(),
      'MMMM' => longMonths[d.month - 1],
      'MMM' => months[d.month - 1],
      'MM' => two(d.month),
      'M' => d.month.toString(),
      'EEE' => days[d.weekday - 1],
      'DD' => two(d.day),
      'HH' => two(d.hour),
      'hh' => two((d.hour - 1) % 12 + 1),
      'mm' => two(d.minute),
      'ss' => two(d.second),
      'SSS' => three(d.millisecond),
      _ => d.hour < 12 ? 'AM' : 'PM',
    },
  );
}
