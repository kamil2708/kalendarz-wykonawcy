import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/job_model.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._internal();
  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  NotificationService._internal();

  Future<void> initialize() async {
    // Inicjalizacja stref czasowych
    tz.initializeTimeZones();

    // Domyślna konfiguracja dla Androida
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // Domyślna konfiguracja dla iOS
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
        debugPrint('Kliknięto powiadomienie z payload: ${details.payload}');
      },
    );

    await _createNotificationChannel();
  }

  Future<void> _createNotificationChannel() async {
    if (Platform.isAndroid) {
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'job_reminders_channel',
        'Przypomnienia o zleceniach',
        description: 'Kanał powiadomień o nadchodzących terminach zleceń',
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

  Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      // Uprawnienie POST_NOTIFICATIONS dla Android 13+
      final bool? notificationsGranted =
          await androidPlugin?.requestNotificationsPermission();

      // Uprawnienie do dokładnych alarmów dla Android 12+
      final bool? exactAlarmsGranted =
          await androidPlugin?.requestExactAlarmsPermission();

      return (notificationsGranted ?? false) && (exactAlarmsGranted ?? true);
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
    // Jeśli użytkownik wybrał brak powiadomienia (0 min)
    if (job.reminderMinutesBefore <= 0) {
      await cancelJobNotification(job.id);
      return;
    }

    final scheduledTime = job.startDateTime.subtract(
      Duration(minutes: job.reminderMinutesBefore),
    );

    // Nie planuj powiadomień dla terminów z przeszłości
    if (scheduledTime.isBefore(DateTime.now())) {
      debugPrint(
          'Powiadomienie dla zlecenia "${job.title}" nie zostało zaplanowane - czas minął.');
      return;
    }

    final tz.TZDateTime tzScheduledTime =
        tz.TZDateTime.from(scheduledTime, tz.local);

    final String reminderText = _getReminderSummary(job.reminderMinutesBefore);

    final AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'job_reminders_channel',
      'Przypomnienia o zleceniach',
      channelDescription: 'Powiadomienia o nadchodzących terminach zleceń',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'Przypomnienie o zleceniu',
      styleInformation: BigTextStyleInformation(
        'Klient: ${job.clientName.isNotEmpty ? job.clientName : "Brak danych"}\n'
        'Lokalizacja: ${job.location.isNotEmpty ? job.location : "Brak"}\n'
        'Start: ${_formatTime(job.startDateTime)}',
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

    try {
      await _notificationsPlugin.zonedSchedule(
        job.notificationId,
        'Nadchodzące zlecenie: ${job.title}',
        'Start o ${_formatTime(job.startDateTime)} (${job.location})',
        tzScheduledTime,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: job.id,
      );
      debugPrint(
          'Zaplanowano powiadomienie na: $tzScheduledTime dla zlecenia ID: ${job.id}');
    } catch (e) {
      debugPrint('Błąd podczas planowania powiadomienia: $e');
    }
  }

  Future<void> cancelJobNotification(String jobId) async {
    final int notificationId = jobId.hashCode.abs() % 2147483647;
    await _notificationsPlugin.cancel(notificationId);
    debugPrint('Anulowano powiadomienie ID: $notificationId (Job: $jobId)');
  }

  String _getReminderSummary(int minutes) {
    if (minutes < 60) return '$minutes min wcześniej';
    if (minutes == 60) return '1 godz. wcześniej';
    if (minutes < 1440) return '${minutes ~/ 60} godz. wcześniej';
    return '${minutes ~/ 1440} dzień wcześniej';
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$hour:$min';
  }
}
