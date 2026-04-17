/// 使用简单掩码格式化时间
String formatDate(DateTime d, String mask) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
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
  return mask
      .replaceAll('YYYY', d.year.toString())
      .replaceAll('MMMM', longMonths[d.month - 1])
      .replaceAll('MMM', months[d.month - 1])
      .replaceAll('EEE', days[d.weekday - 1])
      .replaceAll('DD', two(d.day))
      .replaceAll('HH', two(d.hour))
      .replaceAll('hh', two(d.hour == 0 ? 12 : ((d.hour - 1) % 12) + 1))
      .replaceAll('mm', two(d.minute))
      .replaceAll('ss', two(d.second))
      .replaceAll('SSS', three(d.millisecond))
      .replaceAll('A', d.hour < 12 ? 'AM' : 'PM');
}
