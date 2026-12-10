import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'google_drive_service.dart';
import 'models.dart';
import 'notification_service.dart';

class AppController extends ChangeNotifier {
  static const _notesKey = 'mr_note_flutter_notes_v1';
  static const _remindersKey = 'mr_note_flutter_reminders_v1';
  static const _themeKey = 'mr_note_flutter_dark_theme';
  static const _clientIdKey = 'mr_note_google_client_id';
  static const _clientSecretKey = 'mr_note_google_client_secret';

  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  final List<String> folders = ['Personal', 'Work', 'Ideas', 'Finance', 'Study'];
  List<Note> notes = [];
  List<Reminder> reminders = [];
  String activeFolder = 'All notes';
  String selectedNoteId = '';
  bool darkMode = true;
  bool loading = true;
  String driveStatus = 'Not connected';
  String? driveEmail;
  Timer? _saveTimer;
  Timer? _driveTimer;
  GoogleDriveService? _drive;
  String? _clientId;
  String? _clientSecret;

  Note? get selectedNote {
    for (final note in notes) {
      if (note.id == selectedNoteId && !note.trashed) {
        return note;
      }
    }
    return null;
  }

  String get savedClientId => _clientId ?? '';
  String get savedClientSecret => _clientSecret ?? '';
  int get activeNoteCount => notes.where((n) => !n.trashed).length;
  int get pinnedCount => notes.where((n) => !n.trashed && n.pinned).length;
  int get reminderCount => reminders.where((r) => r.enabled).length;

  Future<void> initialize() async {
    try {
      darkMode = await _prefs.getBool(_themeKey) ?? true;
      notes = Note.decodeAll(await _prefs.getString(_notesKey));
      reminders = Reminder.decodeAll(await _prefs.getString(_remindersKey));
      _clientId = await _prefs.getString(_clientIdKey);
      _clientSecret = await _prefs.getString(_clientSecretKey);
      if (notes.isEmpty) {
        final now = DateTime.now();
        notes = [
          Note(
            id: _id(),
            title: 'Welcome to MR. Note',
            body: 'Your thoughts deserve a beautiful space.\n\nCreate your first note, keep ideas organized, and add reminders when something needs your attention.\n\nEverything is saved on this device automatically.',
            folder: 'Personal',
            tags: ['Welcome', 'Getting started'],
            createdAt: now,
            updatedAt: now,
            pinned: true,
          ),
          Note(
            id: _id(),
            title: 'Work ideas',
            body: 'Capture meeting notes, action items, and useful links here.\n\nUse the reminder button when a note needs a follow-up.',
            folder: 'Work',
            tags: ['Ideas'],
            createdAt: now.subtract(const Duration(minutes: 5)),
            updatedAt: now.subtract(const Duration(minutes: 5)),
          ),
        ];
        await _persist();
      }
      final active = notes.where((n) => !n.trashed).toList();
      selectedNoteId = active.isEmpty ? '' : active.first.id;
      await NotificationService.instance.initialize();
      await NotificationService.instance.rescheduleAll(reminders);
    } catch (e) {
      driveStatus = 'Local storage needs attention';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  String _id() => '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';

  Future<void> _persist() async {
    await _prefs.setString(_notesKey, Note.encodeAll(notes));
    await _prefs.setString(_remindersKey, Reminder.encodeAll(reminders));
  }

  void _changed({bool cloud = true}) {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 280), () async {
      try {
        await _persist();
        if (cloud && _drive != null) {
          _queueDriveSync();
        }
      } catch (_) {
        driveStatus = 'Local save failed';
        notifyListeners();
      }
    });
  }

  void selectNote(String id) {
    selectedNoteId = id;
    notifyListeners();
  }

  void setFolder(String folder) {
    activeFolder = folder;
    notifyListeners();
  }

  void setTheme(bool isDark) {
    darkMode = isDark;
    _prefs.setBool(_themeKey, isDark);
    notifyListeners();
  }

  List<Note> filteredNotes(String query) {
    final q = query.trim().toLowerCase();
    return notes.where((note) {
      if (activeFolder == 'Trash' && !note.trashed) {
        return false;
      }
      if (activeFolder != 'Trash' && note.trashed) {
        return false;
      }
      if (activeFolder == 'Favorites' && !note.pinned) {
        return false;
      }
      if (activeFolder != 'All notes' && activeFolder != 'Trash' && activeFolder != 'Favorites' && note.folder != activeFolder) {
        return false;
      }
      if (q.isEmpty) {
        return true;
      }
      return note.title.toLowerCase().contains(q) ||
          note.body.toLowerCase().contains(q) ||
          note.tags.any((tag) => tag.toLowerCase().contains(q));
    }).toList()
      ..sort((a, b) {
        if (a.pinned != b.pinned) {
          return a.pinned ? -1 : 1;
        }
        return b.updatedAt.compareTo(a.updatedAt);
      });
  }

  Note createNote({String folder = 'Personal'}) {
    final now = DateTime.now();
    final note = Note(
      id: _id(),
      title: 'Untitled note',
      body: '',
      folder: folder,
      tags: const [],
      createdAt: now,
      updatedAt: now,
    );
    notes.insert(0, note);
    selectedNoteId = note.id;
    activeFolder = 'All notes';
    _changed();
    return note;
  }

  void updateNote(String id, {String? title, String? body, String? folder, List<String>? tags}) {
    final index = notes.indexWhere((n) => n.id == id);
    if (index < 0) {
      return;
    }
    notes[index] = notes[index].copyWith(
      title: title,
      body: body,
      folder: folder,
      tags: tags,
      updatedAt: DateTime.now(),
    );
    _changed();
  }

  void togglePin(String id) {
    final index = notes.indexWhere((n) => n.id == id);
    if (index < 0) {
      return;
    }
    notes[index] = notes[index].copyWith(pinned: !notes[index].pinned, updatedAt: DateTime.now());
    _changed();
  }

  void trashNote(String id) {
    final index = notes.indexWhere((n) => n.id == id);
    if (index < 0) {
      return;
    }
    notes[index] = notes[index].copyWith(trashed: true, pinned: false, updatedAt: DateTime.now());
    if (selectedNoteId == id) {
      final next = notes.where((n) => !n.trashed).toList();
      selectedNoteId = next.isEmpty ? '' : next.first.id;
    }
    _changed();
  }

  void restoreNote(String id) {
    final index = notes.indexWhere((n) => n.id == id);
    if (index < 0) {
      return;
    }
    notes[index] = notes[index].copyWith(trashed: false, updatedAt: DateTime.now());
    activeFolder = 'All notes';
    selectedNoteId = id;
    _changed();
  }

  void deleteForever(String id) {
    notes.removeWhere((n) => n.id == id);
    if (selectedNoteId == id) {
      selectedNoteId = '';
    }
    _changed();
  }

  Future<void> addReminder({required String title, required String noteId, required DateTime dueAt, required String repeat}) async {
    final reminder = Reminder(id: _id(), title: title, noteId: noteId, dueAt: dueAt, repeat: repeat);
    reminders.add(reminder);
    await NotificationService.instance.requestPermissions();
    await NotificationService.instance.schedule(reminder);
    _changed();
  }

  Future<void> toggleReminder(Reminder reminder) async {
    final index = reminders.indexWhere((r) => r.id == reminder.id);
    if (index < 0) {
      return;
    }
    final changed = reminder.copyWith(enabled: !reminder.enabled);
    reminders[index] = changed;
    if (changed.enabled) {
      await NotificationService.instance.schedule(changed);
    } else {
      await NotificationService.instance.cancel(changed);
    }
    _changed();
  }

  Future<void> deleteReminder(Reminder reminder) async {
    reminders.removeWhere((r) => r.id == reminder.id);
    await NotificationService.instance.cancel(reminder);
    _changed();
  }

  Future<void> connectDrive({required String clientId, required String clientSecret}) async {
    if (clientId.trim().isEmpty) {
      throw Exception('Enter your Google OAuth Client ID first.');
    }
    _clientId = clientId.trim();
    _clientSecret = clientSecret.trim();
    await _prefs.setString(_clientIdKey, _clientId!);
    await _prefs.setString(_clientSecretKey, _clientSecret!);
    final service = GoogleDriveService(clientId: _clientId!, clientSecret: _clientSecret!);
    driveStatus = 'Opening Google sign-in…';
    notifyListeners();
    try {
      await service.connect();
      _drive = service;
      driveEmail = service.email;
      driveStatus = 'Connected';
      final remote = await service.downloadBackup();
      if (remote != null) {
        await _mergeBackup(remote);
      }
      _queueDriveSync(immediate: true);
      notifyListeners();
    } catch (e) {
      _drive = null;
      driveEmail = null;
      driveStatus = 'Connection failed';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> disconnectDrive() async {
    await _drive?.disconnect();
    _drive = null;
    driveEmail = null;
    driveStatus = 'Not connected';
    notifyListeners();
  }

  Future<void> _mergeBackup(Map<String, dynamic> remote) async {
    final remoteNotes = Note.decodeAll(jsonEncode(remote['notes'] ?? []));
    final remoteReminders = Reminder.decodeAll(jsonEncode(remote['reminders'] ?? remote['alarms'] ?? []));
    final noteMap = {for (final note in notes) note.id: note};
    for (final item in remoteNotes) {
      final local = noteMap[item.id];
      if (local == null || item.updatedAt.isAfter(local.updatedAt)) {
        noteMap[item.id] = item;
      }
    }
    final reminderMap = {for (final reminder in reminders) reminder.id: reminder};
    for (final item in remoteReminders) {
      reminderMap[item.id] ??= item;
    }
    notes = noteMap.values.toList();
    reminders = reminderMap.values.toList();
    await _persist();
    await NotificationService.instance.rescheduleAll(reminders);
  }

  Map<String, dynamic> _backupPayload() => {
        'schemaVersion': 1,
        'app': 'MR. Note',
        'updatedAt': DateTime.now().toIso8601String(),
        'notes': notes.map((n) => n.toJson()).toList(),
        'reminders': reminders.map((r) => r.toJson()).toList(),
      };

  void _queueDriveSync({bool immediate = false}) {
    _driveTimer?.cancel();
    driveStatus = 'Changes pending…';
    notifyListeners();
    _driveTimer = Timer(immediate ? Duration.zero : const Duration(seconds: 2), () async {
      final service = _drive;
      if (service == null) {
        return;
      }
      try {
        driveStatus = 'Syncing…';
        notifyListeners();
        await service.uploadBackup(_backupPayload());
        driveStatus = 'All changes saved to Drive';
      } catch (e) {
        driveStatus = 'Drive sync paused — reconnect to retry';
      }
      notifyListeners();
    });
  }

  Future<String> exportBackup() async => jsonEncode(_backupPayload());

  Future<void> importBackup(String raw) async {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    await _mergeBackup(decoded);
    _changed();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _driveTimer?.cancel();
    super.dispose();
  }
}
