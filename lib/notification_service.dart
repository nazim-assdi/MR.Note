import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'reminder_schedule.dart';

enum ReminderDelivery {
  exact,
  approximate,
  foregroundOnly,
  failed,
  unavailable,
  expired,
  disabled,
}

class ReminderScheduleResult {
  const ReminderScheduleResult(this.delivery);

  final ReminderDelivery delivery;

  bool get scheduled => delivery == ReminderDelivery.exact ||
      delivery == ReminderDelivery.approximate ||
      delivery == ReminderDelivery.foregroundOnly;

  String get message {
    return switch (delivery) {
      ReminderDelivery.exact when Platform.isAndroid =>
        'Alarm saved for the selected local time. Sound and Android vibration are enabled.',
      ReminderDelivery.exact =>
        'Alarm saved for the selected local time. Sound is enabled; actual playback follows this device’s notification settings.',
      ReminderDelivery.approximate =>
        'Reminder saved, but Android exact-alarm access is off. Sound is enabled, but Android may deliver it late. Allow “Alarms & reminders” for exact timing.',
      ReminderDelivery.foregroundOnly when Platform.isWindows =>
        'Desktop alarm saved with the Windows alarm tone. Keep MR. Note running; closing the app stops desktop alarm checks.',
      ReminderDelivery.foregroundOnly =>
        'Desktop alarm saved with a Linux alarm sound request. Support depends on the desktop notification service. Keep MR. Note running.',
      ReminderDelivery.failed =>
        'The alarm could not be scheduled. A new reminder was not saved, or an existing one was left inactive. Check permissions and try again.',
      ReminderDelivery.unavailable =>
        'Notification permission is disabled. Allow notifications, then save the reminder again.',
      ReminderDelivery.expired =>
        'That time has already passed. Choose a future date and time.',
      ReminderDelivery.disabled => 'Reminder turned off.',
    };
  }
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _androidAlarmChannelId = 'mr_note_alarm_v2';
  static const _alarmSoundChannel = MethodChannel('com.ntech.mrnote/alarm_sounds');
  static const _notificationBody = 'A reminder from MR. Note';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Map<String, Reminder> _desktopReminders = {};
  final Map<String, DateTime> _desktopDueAt = {};

  Timer? _desktopTicker;
  bool _ready = false;
  bool _checkingDesktop = false;
  String? _pendingNoteId;
  void Function(String noteId)? onReminderOpened;

  String? takePendingNoteId() {
    final value = _pendingNoteId;
    _pendingNoteId = null;
    return value;
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final noteId = response.payload;
    if (noteId == null || noteId.isEmpty) return;
    _pendingNoteId = noteId;
    onReminderOpened?.call(noteId);
  }

  bool get usesForegroundScheduling => Platform.isWindows || Platform.isLinux;

  Future<void> initialize() async {
    if (_ready) {
      return;
    }

    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Keep the timezone package's default if the operating system lookup
      // isn't available. Scheduling still uses the device's local DateTime.
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings();
    const linux = LinuxInitializationSettings(
      defaultActionName: 'Open MR. Note',
    );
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
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    final launchResponse = launchDetails?.notificationResponse;
    if (launchDetails?.didNotificationLaunchApp == true &&
        launchResponse != null) {
      _handleNotificationResponse(launchResponse);
    }

    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        AndroidNotificationChannel(
          _androidAlarmChannelId,
          'MR. Note alarms',
          description: 'Sound and vibration for note reminders',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 450, 180, 450]),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
    }

    _ready = true;
  }

  Future<bool> requestPermissions() async {
    await initialize();

    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final requested =
          await androidPlugin?.requestNotificationsPermission();
      final enabled = await androidPlugin?.areNotificationsEnabled();
      return enabled ?? requested ?? true;
    }

    if (Platform.isIOS) {
      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
      return await iosPlugin?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    if (Platform.isMacOS) {
      final macPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin>();
      return await macPlugin?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    // Desktop notification servers decide whether to show notifications.
    return true;
  }

  Future<bool> _notificationsAllowed({required bool request}) async {
    if (request) {
      return requestPermissions();
    }

    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      return await androidPlugin?.areNotificationsEnabled() ?? true;
    }

    // iOS/macOS permission prompts are only shown after a user action.
    // The OS will honour the user's existing choice for scheduled alerts.
    return true;
  }

  Future<bool> _exactAlarmAllowed({
    required bool request,
  }) async {
    if (!Platform.isAndroid) {
      return true;
    }

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) {
      return false;
    }

    var allowed =
        await androidPlugin.canScheduleExactNotifications() ?? false;
    if (!allowed && request) {
      await androidPlugin.requestExactAlarmsPermission();
      allowed =
          await androidPlugin.canScheduleExactNotifications() ?? false;
    }
    return allowed;
  }

  int _notificationId(String value) {
    var hash = 0;
    for (final unit in value.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  AndroidNotificationDetails _androidAlarmDetails({
    String? soundUri,
    bool vibrate = true,
  }) {
    final soundKey = '${soundUri ?? 'system'}:${vibrate ? 'vibrate' : 'silent'}';
    final channelId = 'mr_note_alarm_${_notificationId(soundKey).toRadixString(16)}';
    return AndroidNotificationDetails(
      channelId,
      soundUri == null ? 'MR. Note alarms' : 'MR. Note custom alarm tone',
      channelDescription: 'Sound and vibration for note reminders',
      sound: soundUri == null ? null : UriAndroidNotificationSound(soundUri),
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      playSound: true,
      enableVibration: vibrate,
      vibrationPattern: vibrate ? Int64List.fromList([0, 450, 180, 450]) : null,
      autoCancel: true,
      onlyAlertOnce: true,
    );
  }

  Future<String?> pickCustomAlarmSound() async {
    if (!Platform.isAndroid) return null;
    return _alarmSoundChannel.invokeMethod<String>('pickAlarmSound');
  }

  WindowsNotificationDetails _windowsAlarmDetails() =>
      const WindowsNotificationDetails(
        scenario: WindowsNotificationScenario.alarm,
        duration: WindowsNotificationDuration.long,
      );

  LinuxNotificationDetails _linuxAlarmDetails() =>
      LinuxNotificationDetails(
        sound: ThemeLinuxSound('alarm-clock-elapsed'),
        urgency: LinuxNotificationUrgency.critical,
        resident: true,
      );

  Future<ReminderScheduleResult> schedule(
    Reminder reminder, {
    bool requestPermissions = false,
  }) async {
    await initialize();

    if (!reminder.enabled) {
      await cancel(reminder);
      return const ReminderScheduleResult(ReminderDelivery.disabled);
    }

    final now = DateTime.now();
    final scheduledAt = nextReminderOccurrence(
      dueAt: reminder.dueAt,
      repeat: reminder.repeat,
      now: now,
    );
    if (scheduledAt == null) {
      return const ReminderScheduleResult(ReminderDelivery.expired);
    }

    bool notificationsAllowed;
    try {
      notificationsAllowed =
          await _notificationsAllowed(request: requestPermissions);
    } catch (_) {
      return const ReminderScheduleResult(ReminderDelivery.failed);
    }
    if (!notificationsAllowed) {
      return const ReminderScheduleResult(ReminderDelivery.unavailable);
    }

    final id = _notificationId(reminder.id);
    await _plugin.cancel(id: id);
    _desktopReminders.remove(reminder.id);
    _desktopDueAt.remove(reminder.id);

    if (usesForegroundScheduling) {
      _desktopReminders[reminder.id] = reminder;
      _desktopDueAt[reminder.id] = scheduledAt;
      _startDesktopTicker();
      return const ReminderScheduleResult(
        ReminderDelivery.foregroundOnly,
      );
    }

    var exactAlarmAllowed = false;
    try {
      exactAlarmAllowed =
          await _exactAlarmAllowed(request: requestPermissions);
    } catch (_) {
      // Prefer a clearly-reported inexact fallback over claiming exact timing
      // when the operating system cannot verify the special access.
      exactAlarmAllowed = false;
    }
    final repeat = switch (reminder.repeat) {
      'Daily' => DateTimeComponents.time,
      'Weekly' => DateTimeComponents.dayOfWeekAndTime,
      _ => null,
    };

    final androidScheduleMode = exactAlarmAllowed
        ? AndroidScheduleMode.alarmClock
        : AndroidScheduleMode.inexactAllowWhileIdle;

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: reminder.title,
        body: _notificationBody,
        scheduledDate: tz.TZDateTime.from(scheduledAt, tz.local),
        notificationDetails: NotificationDetails(
          android: Platform.isAndroid
              ? _androidAlarmDetails(soundUri: reminder.soundUri, vibrate: reminder.vibrate)
              : null,
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
          macOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: androidScheduleMode,
        matchDateTimeComponents: repeat,
        payload: reminder.noteId,
      );
    } catch (_) {
      try {
        await _plugin.cancel(id: id);
      } catch (_) {
        // Keep the original scheduling failure as the user-visible result.
      }
      return const ReminderScheduleResult(ReminderDelivery.failed);
    }

    return ReminderScheduleResult(
      exactAlarmAllowed
          ? ReminderDelivery.exact
          : ReminderDelivery.approximate,
    );
  }

  void _startDesktopTicker() {
    if (!usesForegroundScheduling || _desktopTicker != null) {
      return;
    }
    // The local-notification plugin doesn't provide a desktop scheduler.
    // Poll at one second while the desktop app is alive and persist reminders
    // so they can be reloaded next time the app starts.
    _desktopTicker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _checkDesktopReminders(),
    );
    _checkDesktopReminders();
  }

  Future<void> _checkDesktopReminders() async {
    if (_checkingDesktop) {
      return;
    }
    _checkingDesktop = true;
    try {
      final now = DateTime.now();
      final dueIds = _desktopDueAt.entries
          .where((entry) => !entry.value.isAfter(now))
          .map((entry) => entry.key)
          .toList();

      for (final reminderId in dueIds) {
        final reminder = _desktopReminders[reminderId];
        if (reminder == null) {
          continue;
        }

        try {
          await _plugin.show(
            id: _notificationId(reminder.id),
            title: reminder.title,
            body: _notificationBody,
            notificationDetails: NotificationDetails(
              linux: _linuxAlarmDetails(),
              windows: _windowsAlarmDetails(),
            ),
            payload: reminder.noteId,
          );
        } catch (_) {
          // Keep the due reminder queued and retry on the next tick.
          continue;
        }

        if (reminder.repeat == 'Never') {
          _desktopReminders.remove(reminderId);
          _desktopDueAt.remove(reminderId);
        } else {
          final next = nextReminderOccurrence(
            dueAt: reminder.dueAt,
            repeat: reminder.repeat,
            now: now,
          );
          if (next == null) {
            _desktopReminders.remove(reminderId);
            _desktopDueAt.remove(reminderId);
          } else {
            _desktopDueAt[reminderId] = next;
          }
        }
      }
    } finally {
      _checkingDesktop = false;
      if (_desktopReminders.isEmpty) {
        _desktopTicker?.cancel();
        _desktopTicker = null;
      }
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
      if (!reminder.enabled) {
        continue;
      }
      try {
        await schedule(reminder, requestPermissions: false);
      } catch (_) {
        // One broken/denied reminder must not prevent the remaining
        // reminders from being restored.
      }
    }
  }

  Future<bool> showTestNotification({String? soundUri}) async {
    await initialize();
    final allowed = await requestPermissions();
    if (!allowed) {
      return false;
    }

    await _plugin.show(
      id: 9001,
      title: 'MR. Note is ready',
      body: 'Your reminder sound and notification are ready on this device.',
      notificationDetails: NotificationDetails(
        android: Platform.isAndroid
            ? _androidAlarmDetails(soundUri: soundUri, vibrate: true)
            : null,
        linux: _linuxAlarmDetails(),
        windows: _windowsAlarmDetails(),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
        macOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
    return true;
  }

  void dispose() {
    _desktopTicker?.cancel();
    _desktopTicker = null;
  }
}
