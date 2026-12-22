import 'package:flutter_test/flutter_test.dart';
import 'package:mr_note/models.dart';

void main() {
  group('Reminder model', () {
    test('preserves custom tone and vibration across backup round trips', () {
      final reminder = Reminder(
        id: 'reminder-1',
        title: 'Call back',
        noteId: 'note-1',
        dueAt: DateTime(2026, 12, 23, 9, 15),
        repeat: 'Weekly',
        soundUri: 'content://media/external/audio/media/15',
        soundLabel: 'Custom device sound',
        vibrate: false,
      );

      final restored = Reminder.fromJson(reminder.toJson());
      expect(restored.id, reminder.id);
      expect(restored.soundUri, reminder.soundUri);
      expect(restored.soundLabel, reminder.soundLabel);
      expect(restored.vibrate, isFalse);
      expect(restored.repeat, 'Weekly');
    });

    test('clearing a custom alarm restores automatic sound only', () {
      final reminder = Reminder(
        id: 'reminder-2',
        title: 'Meeting',
        noteId: 'note-1',
        dueAt: DateTime(2026, 12, 23, 10),
        soundUri: 'content://custom/tone',
        soundLabel: 'Custom',
        vibrate: false,
      );

      final automatic = reminder.copyWith(clearSound: true);
      expect(automatic.soundUri, isNull);
      expect(automatic.soundLabel, 'Automatic');
      expect(automatic.vibrate, isFalse);
    });

    test('older reminder backups default to automatic sound and vibration', () {
      final restored = Reminder.fromJson({
        'id': 'legacy-reminder',
        'title': 'Legacy alarm',
        'noteId': 'note-1',
        'dueAt': '2026-12-23T10:00:00.000',
      });

      expect(restored.soundUri, isNull);
      expect(restored.soundLabel, 'Automatic');
      expect(restored.vibrate, isTrue);
    });
  });

  group('Note model', () {
    test('converts older rich-text note bodies into readable text', () {
      final note = Note.fromJson({
        'id': 'legacy-note',
        'title': 'Old note',
        'body': '<h2>Agenda</h2><p>First item<br>Second item</p>',
        'folder': 'Meetings',
        'tags': 'work, planning',
        'createdAt': '2026-12-20T09:00:00.000',
        'updatedAt': '2026-12-20T09:30:00.000',
      });

      expect(note.body, 'Agenda\nFirst item\nSecond item');
      expect(note.folder, 'Work');
      expect(note.tags, ['work', 'planning']);
    });
  });
}
