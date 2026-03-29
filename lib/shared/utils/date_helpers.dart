import 'package:intl/intl.dart';

String formatDate(DateTime dt) => DateFormat('MMM d, yyyy').format(dt);

String formatTime(DateTime dt) => DateFormat('h:mm a').format(dt);

String todayString() => DateFormat('yyyy-MM-dd').format(DateTime.now());

String dayOfWeek(DateTime dt) => DateFormat('EEEE').format(dt);

String relativeDay(String dateStr) {
  final date = DateTime.tryParse(dateStr);
  if (date == null) return dateStr;

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(date.year, date.month, date.day);
  final diff = target.difference(today).inDays;

  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  return formatDate(date);
}
