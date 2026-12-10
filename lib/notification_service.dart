import 'dart:async';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final Map<String, Reminder> _desktopReminders = {};
  final Map<String, DateTime> _desktopDueAt = {};
  Timer? _desktopTicker;
  bool _ready = false;

  bool get _usesForegroundScheduling => Platform.isWindows || Platform.isLinux;

  Future<void> initialize() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Fall back to the timezone package's default location.
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings();
    const linux = LinuxInitializationSettings(defaultActionName: 'Open MR. Note');
    const windows = WindowsInitializationSettings(
      appName: 'MR. Note',
      appUserModelId: 'com.ntech.mrnote',
      guid: 'b13423c2-0c7e-44b8-a6cf-31c17c3a9c53',
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: android,
        iOS: darwin,
        macOS: darwin,
        linux: linux,
        windows: windows,
      ),
    );
    _ready = true;
  }

  Future<void> requestPermissions() async {
    await initialize();
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    await _plugin
        .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  int _notificationId(String value) {
    var hash = 0;
    for (final unit in value.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }

  DateTime _nextOccurrence(Reminder reminder, DateTime now) {
    var next = reminder.dueAt;
    final step = reminder.repeat == 'Weekly' ? 7 : 1;
    while (!next.isAfter(now)) {
      next = next.add(Duration(days: step));
    }
    return next;
  }

  Future<void> schedule(Reminder reminder) async {
    await initialize();
    final id = _notificationId(reminder.id);
    await _plugin.cancel(id: id);
    _desktopReminders.remove(reminder.id);
    _desktopDueAt.remove(reminder.id);
    if (!reminder.enabled) return;

    if (_usesForegroundScheduling) {
      _desktopReminders[reminder.id] = reminder;
      _desktopDueAt[reminder.id] = reminder.repeat == 'Never'
          ? reminder.dueAt
          : _nextOccurrence(reminder, DateTime.now());
      _startDesktopTicker();
      return;
    }

    final now = DateTime.now();
    final scheduledAt = reminder.repeat == 'Never'
        ? reminder.dueAt
        : _nextOccurrence(reminder, now);
    if (!scheduledAt.isAfter(now)) return;

    final repeat = switch (reminder.repeat) {
      'Daily' => DateTimeComponents.time,
      'Weekly' => DateTimeComponents.dayOfWeekAndTime,
      _ => null,
    };

    await _plugin.zonedSchedule(
      id: id,
      title: reminder.title,
      body: 'A reminder from MR. Note',
      scheduledDate: tz.TZDateTime.from(scheduledAt, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'mr_note_reminders',
          'Note reminders',
          channelDescription: 'Reminders attached to your notes',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
        ),
        windows: const WindowsNotificationDetails(),
        iOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
        macOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: repeat,
      payload: reminder.noteId,
    );
  }

  void _startDesktopTicker() {
    if (!_usesForegroundScheduling || _desktopTicker != null) return;
    _desktopTicker = Timer.periodic(const Duration(seconds: 10), (_) => _checkDesktopReminders());
    _checkDesktopReminders();
  }

  Future<void> _checkDesktopReminders() async {
    final now = DateTime.now();
    final dueIds = _desktopDueAt.entries
        .where((entry) => !entry.value.isAfter(now))
        .map((entry) => entry.key)
        .toList();
    for (final reminderId in dueIds) {
      final reminder = _desktopReminders[reminderId];
      if (reminder == null) continue;
      await _plugin.show(
        id: _notificationId(reminder.id),
        title: reminder.title,
        body: 'A reminder from MR. Note',
        notificationDetails: const NotificationDetails(
          linux: LinuxNotificationDetails(),
          windows: WindowsNotificationDetails(),
        ),
        payload: reminder.noteId,
      );
      if (reminder.repeat == 'Never') {
        _desktopReminders.remove(reminderId);
        _desktopDueAt.remove(reminderId);
      } else {
        final step = reminder.repeat == 'Weekly' ? 7 : 1;
        var next = _desktopDueAt[reminderId] ?? now;
        do {
          next = next.add(Duration(days: step));
        } while (!next.isAfter(now));
        _desktopDueAt[reminderId] = next;
      }
    }
    if (_desktopReminders.isEmpty) {
      _desktopTicker?.cancel();
      _desktopTicker = null;
    }
  }

  Future<void> cancel(Reminder reminder) async {
    await initialize();
    _desktopReminders.remove(reminder.id);
    _desktopDueAt.remove(reminder.id);
    await _plugin.cancel(id: _notificationId(reminder.id));
    if (_desktopReminders.isEmpty) {
      _desktopTicker?.cancel();
      _desktopTicker = null;
    }
  }

  Future<void> rescheduleAll(List<Reminder> reminders) async {
    await initialize();
    _desktopReminders.clear();
    _desktopDueAt.clear();
    _desktopTicker?.cancel();
    _desktopTicker = null;
    for (final reminder in reminders) {
      if (reminder.enabled) await schedule(reminder);
    }
  }

  Future<void> showTestNotification() async {
    await initialize();
    await requestPermissions();
    await _plugin.show(
      id: 9001,
      title: 'MR. Note is ready',
      body: 'Your reminders are working on this device.',
      notificationDetails: const NotificationDetails(
        android: const AndroidNotificationDetails('mr_note_reminders', 'Note reminders'),
        linux: LinuxNotificationDetails(category: LinuxNotificationCategory.reminder),
        windows: WindowsNotificationDetails(),
      ),
    );
  }

  void dispose() {
    _desktopTicker?.cancel();
    _desktopTicker = null;
  }
}
