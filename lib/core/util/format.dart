DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

bool isSameDay(DateTime a, DateTime b) => dateOnly(a) == dateOnly(b);

bool isBeforeDay(DateTime a, DateTime b) => dateOnly(a).isBefore(dateOnly(b));

const _months = [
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

String formatDate(DateTime value) =>
    '${value.day} ${_months[value.month - 1]} ${value.year}';

String formatDateTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  return '${formatDate(local)}, $hour:$minute $period';
}

String dueLabel(DateTime? value) {
  if (value == null) return 'No ready date';
  final today = dateOnly(DateTime.now());
  final day = dateOnly(value);
  if (day == today) return 'Due today';
  if (day.isBefore(today)) {
    final days = today.difference(day).inDays;
    return days == 1 ? 'Overdue by 1 day' : 'Overdue by $days days';
  }
  final days = day.difference(today).inDays;
  if (days == 1) return 'Due tomorrow';
  return 'Due ${formatDate(value)}';
}

String timeAgo(DateTime value) {
  final delta = DateTime.now().difference(value);
  if (delta.inMinutes < 1) return 'Just now';
  if (delta.inMinutes < 60) return '${delta.inMinutes}m ago';
  if (delta.inHours < 24) return '${delta.inHours}h ago';
  if (delta.inDays == 1) return 'Yesterday';
  if (delta.inDays < 7) return '${delta.inDays}d ago';
  return formatDate(value);
}

String money(num value) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final grouped = _indian(parts[0]);
  return '${negative ? '-' : ''}₹$grouped.${parts[1]}';
}

String _indian(String digits) {
  if (digits.length <= 3) return digits;
  final last = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${groups.join(',')},$last';
}

String initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

extension IterableX<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T element) test) {
    for (final item in this) {
      if (test(item)) return item;
    }
    return null;
  }
}
