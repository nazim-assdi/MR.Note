import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';
import 'models.dart';
import 'notification_service.dart';
import 'reminder_schedule.dart';

class AppController extends ChangeNotifier {
  static const _notesKey = 'mr_note_flutter_notes_v1';
  static const _remindersKey = 'mr_note_flutter_reminders_v1';
  static const _themeKey = 'mr_note_flutter_dark_theme';
  static const _themePresetKey = 'mr_note_flutter_theme_preset';
  static const _accentPresetKey = 'mr_note_flutter_accent_preset';
  static const _fontScaleKey = 'mr_note_flutter_font_scale';
  static const _cornerRadiusKey = 'mr_note_flutter_corner_radius';
  static const _compactLayoutKey = 'mr_note_flutter_compact_layout';
  static const _sheetsKey = 'mr_note_flutter_spreadsheets_v1';

  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();
  final List<String> folders = ['Personal', 'Work', 'Ideas', 'Finance', 'Study'];
  List<Note> notes = [];
  List<Reminder> reminders = [];
  List<SpreadsheetBook> spreadsheets = [];
  String themePreset = 'eye';
  String accentPreset = 'blue';
  double fontScale = 1.0;
  double cornerRadius = 16.0;
  bool compactLayout = false;
  String activeFolder = 'All notes';
  String selectedNoteId = '';
  bool darkMode = true;
  bool loading = true;
  String supabaseStatus = 'Not connected';
  String cloudSaveStatus = 'Cloud sync is off';
  String saveStatus = 'All changes saved';
  DateTime? lastSavedAt;
  String? supabaseEmail;
  Timer? _saveTimer;
  Timer? _supabaseTimer;
  Future<void> _persistQueue = Future<void>.value();
  Future<void> _cloudSaveQueue = Future<void>.value();
  RealtimeChannel? _realtimeSubscription;
  SupabaseWorkspaceService? _supabase;

  Note? get selectedNote {
    for (final note in notes) {
      if (note.id == selectedNoteId && !note.trashed) {
        return note;
      }
    }
    return null;
  }

  int get activeNoteCount => notes.where((n) => !n.trashed).length;
  int get pinnedCount => notes.where((n) => !n.trashed && n.pinned).length;
  int get reminderCount => reminders.where((r) => r.enabled).length;

  Future<void> initialize() async {
    try {
      final savedTheme = await _prefs.getString(_themePresetKey);
      themePreset = switch (savedTheme) {
        'eye' => 'warm',
        'paper' => 'formal',
        'midnight' => 'premium',
        'warm' || 'cool' || 'formal' || 'premium' => savedTheme!,
        _ => ((await _prefs.getBool(_themeKey) ?? true) ? 'warm' : 'formal'),
      };
      darkMode = themePreset == 'premium';
      await _prefs.setString(_themePresetKey, themePreset);
      accentPreset = await _prefs.getString(_accentPresetKey) ?? 'blue';
      fontScale = (await _prefs.getDouble(_fontScaleKey) ?? 1.0).clamp(0.85, 1.35).toDouble();
      cornerRadius = (await _prefs.getDouble(_cornerRadiusKey) ?? 16.0).clamp(10.0, 24.0).toDouble();
      compactLayout = await _prefs.getBool(_compactLayoutKey) ?? false;
      notes = Note.decodeAll(await _prefs.getString(_notesKey));
      reminders = Reminder.decodeAll(await _prefs.getString(_remindersKey));
      spreadsheets = SpreadsheetBook.decodeAll(await _prefs.getString(_sheetsKey));
      if (spreadsheets.isEmpty) {
        final workbookId = _id();
        spreadsheets = [
          SpreadsheetBook(
            id: workbookId,
            title: 'Sheet1',
            workbookId: workbookId,
            workbookTitle: 'My first spreadsheet',
            cells: const {'A1': 'Category', 'B1': 'Amount'},
            updatedAt: DateTime.now(),
          ),
        ];
        await _prefs.setString(_sheetsKey, SpreadsheetBook.encodeAll(spreadsheets));
      }
      // Remove credentials saved by older builds; OAuth secrets belong only
      // in the Supabase Google provider configuration.
      await _prefs.remove('mr_note_google_client_id');
      await _prefs.remove('mr_note_google_client_secret');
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
      await _restoreSupabaseSession();
    } catch (e) {
      saveStatus = 'Local storage needs attention';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  String _id() => '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';

  SpreadsheetBook createSpreadsheet({String title = 'Untitled spreadsheet'}) {
    final id = _id();
    final book = SpreadsheetBook(
      id: id,
      title: 'Sheet1',
      workbookId: id,
      workbookTitle: title.trim().isEmpty ? 'Untitled spreadsheet' : title.trim(),
      cells: const {},
      updatedAt: DateTime.now(),
    );
    spreadsheets.insert(0, book);
    _changed();
    return book;
  }

  SpreadsheetBook createSpreadsheetSheet(String workbookId) {
    final workbookSheets = spreadsheets
        .where((sheet) => sheet.parentId == workbookId)
        .toList();
    if (workbookSheets.isEmpty) {
      return createSpreadsheet();
    }
    final template = workbookSheets.first;
    final existingNames = workbookSheets
        .map((sheet) => sheet.title.toLowerCase())
        .toSet();
    var nextSheetNumber = workbookSheets.length + 1;
    while (existingNames.contains('sheet$nextSheetNumber')) {
      nextSheetNumber++;
    }
    final newSheet = SpreadsheetBook(
      id: _id(),
      title: 'Sheet$nextSheetNumber',
      workbookId: workbookId,
      workbookTitle: template.parentTitle,
      cells: const {},
      updatedAt: DateTime.now(),
    );
    final lastIndex = spreadsheets.lastIndexWhere(
      (sheet) => sheet.parentId == workbookId,
    );
    spreadsheets.insert(lastIndex + 1, newSheet);
    _changed();
    return newSheet;
  }

  void renameSpreadsheet(String id, String title) {
    if (title.trim().isEmpty) return;
    final index = spreadsheets.indexWhere((sheet) => sheet.id == id);
    if (index < 0) return;
    final workbookId = spreadsheets[index].parentId;
    final now = DateTime.now();
    spreadsheets = spreadsheets.map((sheet) {
      return sheet.parentId == workbookId
          ? sheet.copyWith(workbookTitle: title.trim(), updatedAt: now)
          : sheet;
    }).toList();
    _changed();
  }

  void renameSpreadsheetSheet(String id, String title) {
    final index = spreadsheets.indexWhere((sheet) => sheet.id == id);
    if (index < 0 || title.trim().isEmpty) return;
    spreadsheets[index] = spreadsheets[index].copyWith(
      title: title.trim(),
      updatedAt: DateTime.now(),
    );
    _changed();
  }

  void updateSpreadsheetCell(String id, String address, String value, {bool notify = true}) {
    updateSpreadsheetCells(id, {address: value}, notify: notify);
  }

  void updateSpreadsheetCells(String id, Map<String, String> changes, {bool notify = true}) {
    final index = spreadsheets.indexWhere((book) => book.id == id);
    if (index < 0 || changes.isEmpty) {
      return;
    }
    final current = spreadsheets[index];
    final cells = Map<String, String>.from(current.cells);
    for (final entry in changes.entries) {
      final key = entry.key.toUpperCase();
      if (entry.value.trim().isEmpty) {
        cells.remove(key);
      } else {
        cells[key] = entry.value;
      }
    }
    spreadsheets[index] = current.copyWith(
      cells: cells,
      updatedAt: DateTime.now(),
    );
    _changed(notify: notify);
  }

  void updateSpreadsheetStyle(
    String id,
    String address,
    Map<String, dynamic> patch,
  ) {
    updateSpreadsheetStyles(id, [address], patch);
  }

  void updateSpreadsheetStyles(
    String id,
    Iterable<String> addresses,
    Map<String, dynamic> patch,
  ) {
    final index = spreadsheets.indexWhere((book) => book.id == id);
    if (index < 0 || patch.isEmpty) return;
    final current = spreadsheets[index];
    final styles = <String, Map<String, dynamic>>{
      for (final entry in current.cellStyles.entries)
        entry.key: Map<String, dynamic>.from(entry.value),
    };
    for (final address in addresses.toSet()) {
      final key = address.toUpperCase();
      final style = styles.putIfAbsent(key, () => <String, dynamic>{});
      for (final entry in patch.entries) {
        if (entry.value == null) {
          style.remove(entry.key);
        } else {
          style[entry.key] = entry.value;
        }
      }
      if (style.isEmpty) styles.remove(key);
    }
    spreadsheets[index] = current.copyWith(
      cellStyles: styles,
      updatedAt: DateTime.now(),
    );
    _changed();
  }

  void updateSpreadsheetDimensions(
    String id, {
    Map<String, double>? columnWidths,
    Map<String, double>? rowHeights,
  }) {
    final index = spreadsheets.indexWhere((book) => book.id == id);
    if (index < 0 || (columnWidths == null && rowHeights == null)) return;
    final current = spreadsheets[index];
    spreadsheets[index] = current.copyWith(
      columnWidths: columnWidths ?? current.columnWidths,
      rowHeights: rowHeights ?? current.rowHeights,
      updatedAt: DateTime.now(),
    );
    _changed();
  }

  void restoreSpreadsheetSnapshot(
    String id,
    Map<String, String> cells,
    Map<String, Map<String, dynamic>> styles,
  ) {
    final index = spreadsheets.indexWhere((book) => book.id == id);
    if (index < 0) return;
    spreadsheets[index] = spreadsheets[index].copyWith(
      cells: Map<String, String>.from(cells),
      cellStyles: {
        for (final entry in styles.entries)
          entry.key: Map<String, dynamic>.from(entry.value),
      },
      updatedAt: DateTime.now(),
    );
    _changed();
  }

  void deleteSpreadsheet(String id) {
    final index = spreadsheets.indexWhere((sheet) => sheet.id == id);
    if (index < 0) return;
    final workbookId = spreadsheets[index].parentId;
    final workbookIds = spreadsheets.map((sheet) => sheet.parentId).toSet();
    if (workbookIds.length <= 1) return;
    spreadsheets.removeWhere((sheet) => sheet.parentId == workbookId);
    _changed();
  }

  void deleteSpreadsheetSheet(String id) {
    final index = spreadsheets.indexWhere((sheet) => sheet.id == id);
    if (index < 0) return;
    final workbookId = spreadsheets[index].parentId;
    final workbookCount = spreadsheets
        .where((sheet) => sheet.parentId == workbookId)
        .length;
    if (workbookCount <= 1) return;
    spreadsheets.removeWhere((sheet) => sheet.id == id);
    _changed();
  }

  Future<void> _persist() {
    // Capture each version before queueing it. Serial writes prevent a slower
    // previous save from finishing after and overwriting a newer snapshot.
    final notesSnapshot = Note.encodeAll(notes);
    final remindersSnapshot = Reminder.encodeAll(reminders);
    final sheetsSnapshot = SpreadsheetBook.encodeAll(spreadsheets);
    final operation = _persistQueue.then((_) async {
      await _prefs.setString(_notesKey, notesSnapshot);
      await _prefs.setString(_remindersKey, remindersSnapshot);
      await _prefs.setString(_sheetsKey, sheetsSnapshot);
    });
    _persistQueue = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> _uploadCloudBackup(
    SupabaseWorkspaceService service,
    Map<String, dynamic> payload,
  ) {
    final operation = _cloudSaveQueue.then((_) async {
      if (service.isSignedIn) {
        await service.uploadBackup(payload);
      }
    });
    _cloudSaveQueue = operation.catchError((Object _) {});
    return operation;
  }

  void _changed({bool cloud = true, bool notify = true}) {
    saveStatus = 'Changes pending';
    if (notify) notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), () async {
      saveStatus = 'Saving locally…';
      notifyListeners();
      try {
        await _persist();
        lastSavedAt = DateTime.now();
        saveStatus = 'Saved on this device';
        if (cloud && _supabase?.isSignedIn == true) {
          _queueSupabaseSync();
        }
      } catch (_) {
        saveStatus = 'Local save failed';
      }
      notifyListeners();
    });
  }

  Future<void> flushLocalSave() async {
    _saveTimer?.cancel();
    _supabaseTimer?.cancel();
    try {
      await _persist();
      lastSavedAt = DateTime.now();
      saveStatus = 'Saved on this device';
    } catch (_) {
      saveStatus = 'Local save failed';
      notifyListeners();
      rethrow;
    }

    final service = _supabase;
    if (service != null && service.isSignedIn) {
      cloudSaveStatus = 'Syncing to Supabase…';
      notifyListeners();
      try {
        await _uploadCloudBackup(service, _backupPayload());
        cloudSaveStatus = 'Synced to Supabase';
      } catch (_) {
        cloudSaveStatus = 'Cloud sync paused · retry on next edit';
      }
    }
    notifyListeners();
  }

  void selectNote(String id) {
    selectedNoteId = id;
    notifyListeners();
  }

  void setFolder(String folder) {
    activeFolder = folder;
    notifyListeners();
  }

  void setTheme(bool isDark) => setThemePreset(isDark ? 'midnight' : 'paper');

  void setThemePreset(String preset) {
    if (!const {'warm', 'cool', 'formal', 'premium'}.contains(preset)) {
      return;
    }
    themePreset = preset;
    darkMode = preset == 'premium';
    unawaited(_prefs.setString(_themePresetKey, preset));
    unawaited(_prefs.setBool(_themeKey, darkMode));
    notifyListeners();
  }

  void setAccentPreset(String preset) {
    if (!const {'blue', 'teal', 'violet', 'amber', 'rose', 'sage'}.contains(preset)) {
      return;
    }
    accentPreset = preset;
    unawaited(_prefs.setString(_accentPresetKey, preset));
    notifyListeners();
  }

  void setFontScale(double value) {
    fontScale = value.clamp(0.85, 1.35).toDouble();
    unawaited(_prefs.setDouble(_fontScaleKey, fontScale));
    notifyListeners();
  }

  void setCornerRadius(double value) {
    cornerRadius = value.clamp(10.0, 24.0).toDouble();
    unawaited(_prefs.setDouble(_cornerRadiusKey, cornerRadius));
    notifyListeners();
  }

  void setCompactLayout(bool value) {
    compactLayout = value;
    unawaited(_prefs.setBool(_compactLayoutKey, value));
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

  Future<ReminderScheduleResult> addReminder({
    required String title,
    required String noteId,
    required DateTime dueAt,
    required String repeat,
    String? soundUri,
    String soundLabel = 'Automatic',
    bool vibrate = true,
  }) async {
    final normalizedDueAt = normalizeReminderTime(dueAt);
    final reminder = Reminder(
      id: _id(),
      title: title,
      noteId: noteId,
      dueAt: normalizedDueAt,
      repeat: repeat,
      soundUri: soundUri,
      soundLabel: soundLabel,
      vibrate: vibrate,
    );
    final result = await NotificationService.instance.schedule(
      reminder,
      requestPermissions: true,
    );
    if (!result.scheduled) {
      return result;
    }
    reminders.add(reminder);
    _changed();
    return result;
  }

  Future<ReminderScheduleResult> updateReminder(
    Reminder reminder, {
    required String title,
    required DateTime dueAt,
    required String repeat,
    String? soundUri,
    required String soundLabel,
    required bool vibrate,
  }) async {
    final index = reminders.indexWhere((item) => item.id == reminder.id);
    if (index < 0) {
      return const ReminderScheduleResult(ReminderDelivery.unavailable);
    }
    final updated = Reminder(
      id: reminder.id,
      title: title,
      noteId: reminder.noteId,
      dueAt: normalizeReminderTime(dueAt),
      repeat: repeat,
      enabled: reminder.enabled,
      soundUri: soundUri,
      soundLabel: soundLabel,
      vibrate: vibrate,
    );
    if (!updated.enabled) {
      await NotificationService.instance.cancel(reminder);
      reminders[index] = updated;
      _changed();
      return const ReminderScheduleResult(ReminderDelivery.disabled);
    }
    final result = await NotificationService.instance.schedule(
      updated,
      requestPermissions: true,
    );
    if (!result.scheduled) {
      // Restore the previous schedule if replacing the alarm failed midway.
      try {
        await NotificationService.instance.schedule(
          reminder,
          requestPermissions: false,
        );
      } catch (_) {
        // Keep the current stored reminder and surface the original failure.
      }
      return result;
    }
    reminders[index] = updated;
    _changed();
    return result;
  }

  Future<ReminderScheduleResult> toggleReminder(Reminder reminder) async {
    final index = reminders.indexWhere((r) => r.id == reminder.id);
    if (index < 0) {
      return const ReminderScheduleResult(ReminderDelivery.unavailable);
    }
    final changed = reminder.copyWith(enabled: !reminder.enabled);
    if (changed.enabled) {
      final result = await NotificationService.instance.schedule(
        changed,
        requestPermissions: true,
      );
      if (!result.scheduled) {
        return result;
      }
      reminders[index] = changed;
      _changed();
      return result;
    }

    await NotificationService.instance.cancel(reminder);
    reminders[index] = changed;
    _changed();
    return const ReminderScheduleResult(ReminderDelivery.disabled);
  }

  Future<ReminderScheduleResult> snoozeReminder(
    Reminder reminder, {
    Duration delay = const Duration(minutes: 5),
  }) async {
    if (delay <= Duration.zero) {
      return const ReminderScheduleResult(ReminderDelivery.expired);
    }
    final snoozed = Reminder(
      id: _id(),
      title: 'Snoozed · ${reminder.title}',
      noteId: reminder.noteId,
      dueAt: roundReminderTimeUp(DateTime.now().add(delay)),
      repeat: 'Never',
      soundUri: reminder.soundUri,
      soundLabel: reminder.soundLabel,
      vibrate: reminder.vibrate,
    );
    final result = await NotificationService.instance.schedule(
      snoozed,
      requestPermissions: true,
    );
    if (result.scheduled) {
      reminders.add(snoozed);
      _changed();
    }
    return result;
  }

  Future<void> deleteReminder(Reminder reminder) async {
    await NotificationService.instance.cancel(reminder);
    reminders.removeWhere((r) => r.id == reminder.id);
    _changed();
  }

  Future<void> _restoreSupabaseSession() async {
    try {
      final service = SupabaseWorkspaceService();
      _supabase = service;
      supabaseEmail = service.email;
      if (service.isSignedIn) {
        final remote = await service.downloadBackup();
        if (remote != null) {
          await _mergeBackup(remote);
        }
        await _startRealtimeSync();
        supabaseStatus = 'Connected';
        cloudSaveStatus = 'Cloud backup ready';
      } else {
        supabaseStatus = 'Ready · sign in with Google';
      }
    } catch (_) {
      supabaseStatus = 'Supabase setup needs attention';
      cloudSaveStatus = 'Cloud sync unavailable';
    }
  }

  Future<void> connectGoogleAccount() => connectSupabase();

  Future<void> connectSupabase() async {
    final service = SupabaseWorkspaceService();
    supabaseStatus = 'Opening Google sign-in…';
    cloudSaveStatus = 'Waiting for Google sign-in';
    notifyListeners();
    try {
      await service.signInWithGoogle();
      _supabase = service;
      supabaseEmail = service.email;
      final remote = await service.downloadBackup();
      if (remote != null) {
        await _mergeBackup(remote);
      } else {
        await _uploadCloudBackup(service, _backupPayload());
      }
      await _startRealtimeSync();
      supabaseStatus = 'Connected';
      cloudSaveStatus = 'Synced to Supabase';
      notifyListeners();
    } catch (error) {
      supabaseStatus = 'Connection failed';
      cloudSaveStatus = 'Cloud sync paused';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _startRealtimeSync() async {
    await _realtimeSubscription?.unsubscribe();
    final service = _supabase;
    if (service == null || !service.isSignedIn) {
      return;
    }
    _realtimeSubscription = service.watchBackup((remote) async {
      if (remote == null) {
        return;
      }
      final remoteUpdated = DateTime.tryParse(remote['updatedAt']?.toString() ?? '');
      if (remoteUpdated != null && lastSavedAt != null && !remoteUpdated.isAfter(lastSavedAt!)) {
        return;
      }
      await _mergeBackup(remote);
      cloudSaveStatus = 'Updated from another device';
      notifyListeners();
    });
  }

  Future<void> disconnectSupabase() async {
    _supabaseTimer?.cancel();
    await _realtimeSubscription?.unsubscribe();
    _realtimeSubscription = null;
    await _supabase?.signOut();
    _supabase = null;
    supabaseEmail = null;
    supabaseStatus = 'Not connected';
    cloudSaveStatus = 'Cloud sync is off';
    notifyListeners();
  }

  void _queueSupabaseSync({bool immediate = false}) {
    _supabaseTimer?.cancel();
    cloudSaveStatus = 'Changes pending';
    notifyListeners();
    _supabaseTimer = Timer(immediate ? Duration.zero : const Duration(seconds: 2), () async {
      final service = _supabase;
      if (service == null || !service.isSignedIn) {
      return;
    }
      try {
        cloudSaveStatus = 'Syncing to Supabase…';
        notifyListeners();
        await _uploadCloudBackup(service, _backupPayload());
        cloudSaveStatus = 'Synced to Supabase';
      } catch (_) {
        cloudSaveStatus = 'Cloud sync paused · retry on next edit';
      }
      notifyListeners();
    });
  }

  Future<void> _mergeBackup(Map<String, dynamic> remote) async {
    final remoteNotes = Note.decodeAll(jsonEncode(remote['notes'] ?? []));
    final remoteReminders = Reminder.decodeAll(jsonEncode(remote['reminders'] ?? remote['alarms'] ?? []));
    final remoteSheets = SpreadsheetBook.decodeAll(jsonEncode(remote['sheets'] ?? []));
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
    final sheetMap = {for (final sheet in spreadsheets) sheet.id: sheet};
    for (final incoming in remoteSheets) {
      final local = sheetMap[incoming.id];
      if (local == null || incoming.updatedAt.isAfter(local.updatedAt)) {
        sheetMap[incoming.id] = incoming;
      }
    }
    spreadsheets = sheetMap.values.toList();
    await _persist();
    await NotificationService.instance.rescheduleAll(reminders);
  }

  Map<String, dynamic> _backupPayload() => {
        'schemaVersion': 1,
        'app': 'MR. Note',
        'updatedAt': DateTime.now().toIso8601String(),
        'notes': notes.map((n) => n.toJson()).toList(),
        'reminders': reminders.map((r) => r.toJson()).toList(),
        'sheets': spreadsheets.map((sheet) => sheet.toJson()).toList(),
      };

  Future<String> exportBackup() async => jsonEncode(_backupPayload());

  Future<void> importBackup(String raw) async {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    await _mergeBackup(decoded);
    _changed();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _supabaseTimer?.cancel();
    unawaited(_realtimeSubscription?.unsubscribe() ?? Future<void>.value());
    super.dispose();
  }
}
