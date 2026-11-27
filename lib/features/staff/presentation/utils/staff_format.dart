// Small formatting helpers (no intl dependency needed).
String formatMoney(double value) => 'RM ${value.toStringAsFixed(2)}';

String formatTime(DateTime? time) {
  if (time == null) return '--:--';
  final local = time.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
}

String formatDate(DateTime date) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final local = date.toLocal();
  return '${days[local.weekday - 1]}, ${local.day} ${months[local.month - 1]} ${local.year}';
}

String formatDateTime(DateTime? time) => time == null ? 'Unknown time' : '${formatDate(time)} · ${formatTime(time)}';
