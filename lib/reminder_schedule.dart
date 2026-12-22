/// Local date/time helpers for reminders.
///
/// Reminders are minute-precision. Keeping seconds and milliseconds at zero
/// prevents a newly-created reminder from drifting past the minute selected
/// in the date/time picker.
DateTime normalizeReminderTime(DateTime value) => DateTime(
      value.year,
      value.month,
      value.day,
      value.hour,
      value.minute,
    );

/// Rounds a target time up to minute precision, so a snooze never fires early.
DateTime roundReminderTimeUp(DateTime value) {
  final minute = normalizeReminderTime(value);
  return minute.isBefore(value) ? minute.add(const Duration(minutes: 1)) : minute;
}

/// Returns the next local-wall-clock occurrence for a reminder.
///
/// - One-time reminders return null when their selected time has passed.
/// - Daily and weekly reminders keep the selected local hour/minute.
/// - The first occurrence is never moved earlier than the original due date.
DateTime? nextReminderOccurrence({
  required DateTime dueAt,
  required String repeat,
  required DateTime now,
}) {
  final due = normalizeReminderTime(dueAt.toLocal());
  final current = now.toLocal();

  if (repeat == 'Never') {
    return due.isAfter(current) ? due : null;
  }

  if (due.isAfter(current)) {
    return due;
  }

  final todayAtSelectedTime = DateTime(
    current.year,
    current.month,
    current.day,
    due.hour,
    due.minute,
  );

  if (repeat == 'Daily') {
    if (todayAtSelectedTime.isAfter(current)) {
      return todayAtSelectedTime;
    }
    return DateTime(
      current.year,
      current.month,
      current.day + 1,
      due.hour,
      due.minute,
    );
  }

  if (repeat == 'Weekly') {
    final daysUntilSelectedWeekday =
        (due.weekday - current.weekday + DateTime.daysPerWeek) %
            DateTime.daysPerWeek;
    var candidate = DateTime(
      current.year,
      current.month,
      current.day + daysUntilSelectedWeekday,
      due.hour,
      due.minute,
    );
    if (!candidate.isAfter(current)) {
      candidate = DateTime(
        candidate.year,
        candidate.month,
        candidate.day + DateTime.daysPerWeek,
        due.hour,
        due.minute,
      );
    }
    return candidate;
  }

  // Unknown repeat values are treated as one-time reminders instead of
  // silently creating an unexpected recurrence.
  return due.isAfter(current) ? due : null;
}
