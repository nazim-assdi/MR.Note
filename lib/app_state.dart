import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'google_drive_service.dart';
import 'supabase_service.dart';
import 'models.dart';
import 'notification_service.dart';

class AppController extends ChangeNotifier {
  static const _defaultGoogleClientId = '940241984722-bjf7t0s4knvu3rdvvam60pbcol3ml11f.apps.googleusercontent.com';
  static const _notesKey = 'mr_note_flutter_notes_v1';
  static const _remindersKey = 'mr_note_flutter_reminders_v1';
  static const _themeKey = 'mr_note_flutter_dark_theme';
  static const _themePresetKey = 'mr_note_flutter_theme_preset';
  static const _accentPresetKey = 'mr_note_flutter_accent_preset';
  static const _fontScaleKey = 'mr_note_flutter_font_scale';
  static const _cornerRadiusKey = 'mr_note_flutter_corner_radius';
  static const _compactLayoutKey = 'mr_note_flutter_compact_layout';
  static const _sheetsKey = 'mr_note_flutter_spreadsheets_v1';
  static const _clientIdKey = 'mr_note_google_client_id';
  static const _clientSecretKey = 'mr_note_google_client_secret';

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
  String driveStatus = 'Not connected';
  String? driveEmail;
  String supabaseStatus = 'Not connected';
  String cloudSaveStatus = 'Cloud sync is off';
  String saveStatus = 'All changes saved';
  DateTime? lastSavedAt;
  String? supabaseEmail;
  Timer? _saveTimer;
  Timer? _driveTimer;
  Timer? _supabaseTimer;
  RealtimeChannel? _realtimeSubscription;
  GoogleDriveService? _drive;
  SupabaseWorkspaceService? _supabase;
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
      themePreset = await _prefs.getString(_themePresetKey) ?? ((await _prefs.getBool(_themeKey) ?? true) ? 'eye' : 'paper');
      darkMode = themePreset == 'midnight';
      accentPreset = await _prefs.getString(_accentPresetKey) ?? 'blue';
      fontScale = (await _prefs.getDouble(_fontScaleKey) ?? 1.0).clamp(0.9, 1.2).toDouble();
      cornerRadius = (await _prefs.getDouble(_cornerRadiusKey) ?? 16.0).clamp(10.0, 24.0).toDouble();
      compactLayout = await _prefs.getBool(_compactLayoutKey) ?? false;
      notes = Note.decodeAll(await _prefs.getString(_notesKey));
      reminders = Reminder.decodeAll(await _prefs.getString(_remindersKey));
      spreadsheets = SpreadsheetBook.decodeAll(await _prefs.getString(_sheetsKey));
      if (spreadsheets.isEmpty) {
        spreadsheets = [SpreadsheetBook(id: _id(), title: 'My first spreadsheet', cells: const {'A1': 'Category', 'B1': 'Amount'}, updatedAt: DateTime.now())];
        await _prefs.setString(_sheetsKey, SpreadsheetBook.encodeAll(spreadsheets));
      }
      _clientId = _defaultGoogleClientId;
      await _prefs.setString(_clientIdKey, _defaultGoogleClientId);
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
      await _restoreSupabaseSession();
    } catch (e) {
      driveStatus = 'Local storage needs attention';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  String _id() => '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';

  SpreadsheetBook createSpreadsheet({String title = 'Untitled spreadsheet'}) {
    final book = SpreadsheetBook(id: _id(), title: title, cells: const {}, updatedAt: DateTime.now());
    spreadsheets.insert(0, book);
    _changed();
    return book;
  }

  void renameSpreadsheet(String id, String title) {
    final index = spreadsheets.indexWhere((book) => book.id == id);
    if (index < 0 || title.trim().isEmpty) {
      return;
    }
    spreadsheets[index] = spreadsheets[index].copyWith(title: title.trim(), updatedAt: DateTime.now());
    _changed();
  }

  void updateSpreadsheetCell(String id, String address, String value) {
    final index = spreadsheets.indexWhere((book) => book.id == id);
    if (index < 0) {
      return;
    }
    final current = spreadsheets[index];
    final cells = Map<String, String>.from(current.cells);
    final key = address.toUpperCase();
    if (value.trim().isEmpty) {
      cells.remove(key);
    } else {
      cells[key] = value;
    }
    spreadsheets[index] = current.copyWith(cells: cells, updatedAt: DateTime.now());
    _changed();
  }

  void deleteSpreadsheet(String id) {
    if (spreadsheets.length <= 1) {
      return;
    }
    spreadsheets.removeWhere((book) => book.id == id);
    _changed();
  }

  Future<void> _persist() async {
    await _prefs.setString(_notesKey, Note.encodeAll(notes));
    await _prefs.setString(_remindersKey, Reminder.encodeAll(reminders));
    await _prefs.setString(_sheetsKey, SpreadsheetBook.encodeAll(spreadsheets));
  }

  void _changed({bool cloud = true}) {
    saveStatus = 'Changes pending';
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), () async {
      saveStatus = 'Saving locally…';
      notifyListeners();
      try {
        await _persist();
        lastSavedAt = DateTime.now();
        saveStatus = 'Saved on this device';
        if (cloud && _drive != null) {
          _queueDriveSync();
        }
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
    try {
      await _persist();
      lastSavedAt = DateTime.now();
      saveStatus = 'Saved on this device';
      if (_drive != null) {
        _queueDriveSync();
      }
      if (_supabase?.isSignedIn == true) {
        _queueSupabaseSync();
      }
      notifyListeners();
    } catch (_) {
      saveStatus = 'Local save failed';
      notifyListeners();
      rethrow;
    }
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
    if (!const {'paper', 'eye', 'midnight'}.contains(preset)) {
      return;
    }
    themePreset = preset;
    darkMode = preset == 'midnight';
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
    fontScale = value.clamp(0.9, 1.2).toDouble();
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

  Future<void> connectGoogleAccount({String? clientSecret}) async {
    final suppliedSecret = clientSecret?.trim();
    if (suppliedSecret != null && suppliedSecret.isNotEmpty) {
      _clientSecret = suppliedSecret;
      await _prefs.setString(_clientSecretKey, suppliedSecret);
    }
    final secret = _clientSecret ?? '';
    if ((Platform.isWindows || Platform.isLinux) && secret.isEmpty) {
      throw StateError(
        'Enter your Google OAuth Web Client Secret once to connect on desktop. '
        'It will be saved locally on this device.',
      );
    }
    await connectSupabase(
      googleClientId: _defaultGoogleClientId,
      googleClientSecret: secret,
    );
  }

  Future<void> connectSupabase({required String googleClientId, required String googleClientSecret}) async {
    if (googleClientId.trim().isEmpty) {
      throw ArgumentError('Google OAuth Client ID is required.');
    }
    _clientId = googleClientId.trim();
    _clientSecret = googleClientSecret.trim();
    await _prefs.setString(_clientIdKey, _clientId!);
    await _prefs.setString(_clientSecretKey, _clientSecret!);
    final service = SupabaseWorkspaceService();
    supabaseStatus = 'Opening Google sign-in…';
    cloudSaveStatus = 'Waiting for Google sign-in';
    notifyListeners();
    try {
      await service.signInWithGoogle(clientId: _clientId!, clientSecret: _clientSecret!);
      _supabase = service;
      supabaseEmail = service.email;
      final remote = await service.downloadBackup();
      if (remote != null) {
        await _mergeBackup(remote);
      } else {
        await service.uploadBackup(_backupPayload());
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
        await service.uploadBackup(_backupPayload());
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
    _supabaseTimer?.cancel();
    unawaited(_realtimeSubscription?.unsubscribe() ?? Future<void>.value());
    super.dispose();
  }
}
