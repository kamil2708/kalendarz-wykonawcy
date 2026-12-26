import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/job_model.dart';

class NotificationPermissionStatus {
  final bool notificationsGranted;
  final bool exactAlarmsGranted;

  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
  });
}

class NotificationService {
  static final NotificationService instance = NotificationService._internal();
  static const String _channelId = 'job_reminders_channel';
  static const String _channelName = 'Przypomnienia o zleceniach';
  static const String _channelDescription =
      'Powiadomienia o nadchodzących terminach zleceń';

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  String _localTimezoneName = 'Europe/Warsaw';
  void Function(String jobId)? _onNotificationTap;

  NotificationService._internal();

  String get localTimezoneName => _localTimezoneName;

  void setOnNotificationTap(void Function(String jobId) callback) {
    _onNotificationTap = callback;
  }

  Future<void> initialize() async {
    if (_initialized) return;

    // 1. Inicjalizacja bazy stref czasowych + ustawienie lokalnej strefy urządzenia!
    tz.initializeTimeZones();
    await _configureLocalTimezone();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings darwinSettings =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _notificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        final payload = details.payload;
        if (payload != null && payload.isNotEmpty) {
          _onNotificationTap?.call(payload);
        }
      },
    );

    await _createNotificationChannel();
    _initialized = true;
  }

  Future<void> _configureLocalTimezone() async {
    try {
      final TimezoneInfo tzInfo = await FlutterTimezone.getLocalTimezone();
      _localTimezoneName = tzInfo.identifier;
      tz.setLocalLocation(tz.getLocation(_localTimezoneName));
    } catch (e) {
      debugPrint(
        'Nie udało się odczytać strefy urządzenia ($e), używam Europe/Warsaw.',
      );
      try {
        _localTimezoneName = 'Europe/Warsaw';
        tz.setLocalLocation(tz.getLocation(_localTimezoneName));
      } catch (_) {
        _localTimezoneName = 'UTC';
        tz.setLocalLocation(tz.UTC);
      }
    }
  }

  Future<String?> getLaunchJobId() async {
    try {
      final details =
          await _notificationsPlugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        final payload = details?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          return payload;
        }
      }
    } catch (e) {
      debugPrint('Błąd odczytu launch details: $e');
    }
    return null;
  }

  Future<void> _createNotificationChannel() async {
    if (Platform.isAndroid) {
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      );

      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      await androidPlugin?.createNotificationChannel(channel);
    }
  }

  Future<NotificationPermissionStatus> getPermissionStatus() async {
    if (Platform.isAndroid) {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      final notificationsEnabled =
          await androidPlugin?.areNotificationsEnabled() ?? false;
      final exactAlarmsAllowed =
          await androidPlugin?.canScheduleExactNotifications() ?? false;

      return NotificationPermissionStatus(
        notificationsGranted: notificationsEnabled,
        exactAlarmsGranted: exactAlarmsAllowed,
      );
    }
    return const NotificationPermissionStatus(
      notificationsGranted: true,
      exactAlarmsGranted: true,
    );
  }

  Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      final bool? notificationsGranted =
          await androidPlugin?.requestNotificationsPermission();

      bool exactAlarmsGranted =
          await androidPlugin?.canScheduleExactNotifications() ?? true;
      if (!exactAlarmsGranted) {
        exactAlarmsGranted =
            await androidPlugin?.requestExactAlarmsPermission() ?? false;
      }

      return (notificationsGranted ?? false) && exactAlarmsGranted;
    } else if (Platform.isIOS) {
      final iOSPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();

      final bool? result = await iOSPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return result ?? false;
    }
    return false;
  }

  Future<void> scheduleJobNotification(Job job) async {
    if (job.isDeleted || job.reminderMinutesBefore <= 0) {
      await cancelJobNotification(job.notificationId);
      return;
    }

    final scheduledTime = job.startDateTime.subtract(
      Duration(minutes: job.reminderMinutesBefore),
    );

    if (!scheduledTime.isAfter(DateTime.now())) {
      await cancelJobNotification(job.notificationId);
      return;
    }

    // Buduj TZDateTime bezpośrednio w lokalnej strefie, aby uniknąć przesunięć czasu letniego/zimowego.
    final tz.TZDateTime tzScheduledTime = tz.TZDateTime(
      tz.local,
      scheduledTime.year,
      scheduledTime.month,
      scheduledTime.day,
      scheduledTime.hour,
      scheduledTime.minute,
      scheduledTime.second,
    );

    final String reminderText = _getReminderSummary(job.reminderMinutesBefore);
    final String locationLine =
        job.location.isNotEmpty ? job.location : 'Brak podanej lokalizacji';

    final AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'Przypomnienie o zleceniu',
      styleInformation: BigTextStyleInformation(
        'Klient: ${job.clientName.isNotEmpty ? job.clientName : "Brak danych"}\n'
        'Lokalizacja: $locationLine\n'
        'Start: ${_formatDateTime(job.startDateTime)}',
        contentTitle: 'Zbliża się zlecenie: ${job.title}',
        summaryText: reminderText,
      ),
    );

    final NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    AndroidScheduleMode mode = AndroidScheduleMode.exactAllowWhileIdle;
    if (Platform.isAndroid) {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final canExact =
          await androidPlugin?.canScheduleExactNotifications() ?? false;
      if (!canExact) {
        mode = AndroidScheduleMode.inexactAllowWhileIdle;
      }
    }

    try {
      await _notificationsPlugin.zonedSchedule(
        job.notificationId,
        'Nadchodzące zlecenie: ${job.title}',
        'Start: ${_formatDateTime(job.startDateTime)} • $locationLine',
        tzScheduledTime,
        notificationDetails,
        androidScheduleMode: mode,
        payload: job.id,
      );
      debugPrint(
        'Zaplanowano powiadomienie ($mode) na $tzScheduledTime dla ID=${job.notificationId}',
      );
    } catch (e) {
      // Fallback gdy system zablokował dokładne alarmy w trakcie działania
      if (mode == AndroidScheduleMode.exactAllowWhileIdle) {
        try {
          await _notificationsPlugin.zonedSchedule(
            job.notificationId,
            'Nadchodzące zlecenie: ${job.title}',
            'Start: ${_formatDateTime(job.startDateTime)} • $locationLine',
            tzScheduledTime,
            notificationDetails,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: job.id,
          );
          debugPrint(
            'Fallback: zaplanowano niedokładne powiadomienie dla ID=${job.notificationId}',
          );
        } catch (fallbackError) {
          debugPrint('Błąd planowania powiadomienia (fallback): $fallbackError');
        }
      } else {
        debugPrint('Błąd podczas planowania powiadomienia: $e');
      }
    }
  }

  Future<void> rescheduleAllNotifications(List<Job> jobs) async {
    for (final job in jobs) {
      await scheduleJobNotification(job);
    }
  }

  Future<void> sendTestNotification() async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
    );

    const NotificationDetails details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    await _notificationsPlugin.show(
      999999,
      'Test powiadomień — Kalendarz Wykonawcy',
      'Powiadomienia działają poprawnie (strefa: $_localTimezoneName).',
      details,
    );
  }

  Future<void> cancelJobNotification(int notificationId) async {
    await _notificationsPlugin.cancel(notificationId);
  }

  String _getReminderSummary(int minutes) {
    if (minutes < 60) return '$minutes min wcześniej';
    if (minutes == 60) return '1 godz. wcześniej';
    if (minutes < 1440) return '${minutes ~/ 60} godz. wcześniej';
    return '${minutes ~/ 1440} dzień wcześniej';
  }

  String _formatDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$d.$mo $h:$m';
  }
}
