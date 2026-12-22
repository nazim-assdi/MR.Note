import 'package:flutter_test/flutter_test.dart';
import 'package:mr_note/reminder_schedule.dart';

void main() {
  group('Reminder schedule helpers', () {
    test('normalizes reminders to the selected minute', () {
      expect(
        normalizeReminderTime(DateTime(2026, 12, 15, 9, 30, 47, 812)),
        DateTime(2026, 12, 15, 9, 30),
      );
    });

    test('rounds snooze targets up so the five-minute delay is never shortened', () {
      final target = DateTime(2026, 12, 22, 10, 0, 58, 400);
      expect(
        roundReminderTimeUp(target),
        DateTime(2026, 12, 22, 10, 1),
      );
      expect(
        roundReminderTimeUp(DateTime(2026, 12, 22, 10, 1)),
        DateTime(2026, 12, 22, 10, 1),
      );
    });

    test('does not schedule a one-time reminder in the past', () {
      final next = nextReminderOccurrence(
        dueAt: DateTime(2026, 12, 15, 9, 30),
        repeat: 'Never',
        now: DateTime(2026, 12, 15, 9, 31),
      );
      expect(next, isNull);
    });

    test('keeps a future first occurrence for daily reminders', () {
      final next = nextReminderOccurrence(
        dueAt: DateTime(2026, 12, 20, 8, 15),
        repeat: 'Daily',
        now: DateTime(2026, 12, 15, 10),
      );
      expect(next, DateTime(2026, 12, 20, 8, 15));
    });

    test('moves a missed daily reminder to the next local day', () {
      final next = nextReminderOccurrence(
        dueAt: DateTime(2026, 12, 15, 8, 15),
        repeat: 'Daily',
        now: DateTime(2026, 12, 15, 10),
      );
      expect(next, DateTime(2026, 12, 16, 8, 15));
    });

    test('keeps a weekly reminder on its original weekday and time', () {
      // Tuesday 09:30 has passed; the next occurrence is next Tuesday.
      final next = nextReminderOccurrence(
        dueAt: DateTime(2026, 12, 8, 9, 30),
        repeat: 'Weekly',
        now: DateTime(2026, 12, 15, 10),
      );
      expect(next, DateTime(2026, 12, 22, 9, 30));
    });

    test('does not skip a later weekly occurrence in the same week', () {
      // Tuesday 09:30 is still ahead on Monday.
      final next = nextReminderOccurrence(
        dueAt: DateTime(2026, 12, 8, 9, 30),
        repeat: 'Weekly',
        now: DateTime(2026, 12, 14, 10),
      );
      expect(next, DateTime(2026, 12, 15, 9, 30));
    });

    test('treats unknown repeat values as one-time reminders', () {
      final next = nextReminderOccurrence(
        dueAt: DateTime(2026, 12, 16, 8, 0),
        repeat: 'Unexpected',
        now: DateTime(2026, 12, 15, 10),
      );
      expect(next, DateTime(2026, 12, 16, 8, 0));
    });
  });
}
