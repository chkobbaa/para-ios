String formatRelativeTime(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 60) {
    final minutes = diff.inMinutes.clamp(1, 59);
    return 'il y a $minutes min';
  }
  if (diff.inHours < 24) {
    final hours = diff.inHours.clamp(1, 23);
    return 'il y a $hours h';
  }
  final days = diff.inDays.clamp(1, 7);
  return 'il y a $days j';
}
