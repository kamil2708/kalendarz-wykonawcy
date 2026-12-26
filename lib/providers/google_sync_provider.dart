import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/google_calendar_event_item.dart';
import '../models/job_model.dart';
import '../services/database_service.dart';
import '../services/google_calendar_service.dart';
import 'job_provider.dart';

class GoogleSyncProvider extends ChangeNotifier {
  static const String _prefCalendarId = 'gcal_selected_calendar_id';
  static const String _prefCalendarName = 'gcal_selected_calendar_name';
  static const String _prefAutoSync = 'gcal_auto_sync';
  static const String _prefLastSync = 'gcal_last_sync_iso';

  final GoogleCalendarService _service = GoogleCalendarService.instance;
  final DatabaseService _dbService = DatabaseService.instance;

  GoogleSignInAccount? _account;
  List<GoogleCalendarSummary> _calendars = [];
  List<GoogleCalendarEventItem> _externalEvents = [];
  Map<DateTime, List<GoogleCalendarEventItem>> _externalEventsByDay = {};

  String _selectedCalendarId = 'primary';
  String _selectedCalendarName = 'Główny kalendarz';
  bool _autoSyncEnabled = true;
  bool _isSigningIn = false;
  bool _isSyncing = false;
  DateTime? _lastSyncAt;
  String? _lastError;
  String? _lastStatusMessage;

  bool get isConfigured => _service.isConfigured;
  GoogleSignInAccount? get account => _account;
  bool get isSignedIn => _account != null;
  List<GoogleCalendarSummary> get calendars => _calendars;
  List<GoogleCalendarEventItem> get externalEvents => _externalEvents;
  String get selectedCalendarId => _selectedCalendarId;
  String get selectedCalendarName => _selectedCalendarName;
  bool get autoSyncEnabled => _autoSyncEnabled;
  bool get isSigningIn => _isSigningIn;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastError => _lastError;
  String? get lastStatusMessage => _lastStatusMessage;

  GoogleSyncProvider() {
    _bootstrap();
  }

  static DateTime _normalizeDay(DateTime day) {
    return DateTime(day.year, day.month, day.day);
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    _selectedCalendarId = prefs.getString(_prefCalendarId) ?? 'primary';
    _selectedCalendarName =
        prefs.getString(_prefCalendarName) ?? 'Główny kalendarz';
    _autoSyncEnabled = prefs.getBool(_prefAutoSync) ?? true;
    final rawLastSync = prefs.getString(_prefLastSync);
    if (rawLastSync != null && rawLastSync.isNotEmpty) {
      _lastSyncAt = DateTime.tryParse(rawLastSync);
    }

    if (isConfigured) {
      _account = await _service.attemptRestoreSession();
      if (_account != null) {
        await refreshCalendars(silent: true);
      }
    }
    notifyListeners();
  }

  void _rebuildExternalIndex() {
    final map = <DateTime, List<GoogleCalendarEventItem>>{};
    for (final event in _externalEvents) {
      final startDay = _normalizeDay(event.startDateTime);
      final endDay = _normalizeDay(event.endDateTime);
      DateTime current = startDay;
      int safetyDays = 0;
      while (!current.isAfter(endDay) && safetyDays < 366) {
        if (event.occursOnDay(current)) {
          map.putIfAbsent(current, () => []).add(event);
        }
        current = DateTime(current.year, current.month, current.day + 1);
        safetyDays++;
      }
    }
    _externalEventsByDay = map;
  }

  List<GoogleCalendarEventItem> getExternalEventsForDay(DateTime day) {
    return _externalEventsByDay[_normalizeDay(day)] ?? const [];
  }

  Future<bool> signIn() async {
    _isSigningIn = true;
    _lastError = null;
    _lastStatusMessage = null;
    notifyListeners();

    try {
      _account = await _service.signIn();
      await refreshCalendars(silent: true);
      _lastStatusMessage = 'Połączono z kontem ${_account?.email ?? ""}.';
      return true;
    } catch (e) {
      _lastError = e.toString();
      return false;
    } finally {
      _isSigningIn = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    await _service.disconnect();
    _account = null;
    _calendars = [];
    _externalEvents = [];
    _externalEventsByDay = {};
    _lastError = null;
    _lastStatusMessage = 'Odłączono konto Google.';
    notifyListeners();
  }

  Future<void> refreshCalendars({bool silent = false}) async {
    if (!isSignedIn) return;
    try {
      _calendars = await _service.listCalendars();
      final exists = _calendars.any((c) => c.id == _selectedCalendarId);
      if (!exists && _calendars.isNotEmpty) {
        final primary = _calendars.firstWhere(
          (c) => c.isPrimary,
          orElse: () => _calendars.first,
        );
        await selectCalendar(primary);
      }
      if (!silent) {
        notifyListeners();
      }
    } catch (e) {
      _lastError = e.toString();
      if (!silent) {
        notifyListeners();
      }
    }
  }

  Future<void> selectCalendar(GoogleCalendarSummary calendar) async {
    _selectedCalendarId = calendar.id;
    _selectedCalendarName = calendar.name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefCalendarId, calendar.id);
    await prefs.setString(_prefCalendarName, calendar.name);
    notifyListeners();
  }

  Future<void> setAutoSyncEnabled(bool enabled) async {
    _autoSyncEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAutoSync, enabled);
    notifyListeners();
  }

  Future<void> syncNow(JobProvider jobProvider) async {
    if (_isSyncing) return;
    if (!isSignedIn) {
      _lastError = 'Najpierw połącz konto Google w Ustawieniach.';
      notifyListeners();
      return;
    }

    _isSyncing = true;
    _lastError = null;
    _lastStatusMessage = null;
    notifyListeners();

    int pushed = 0;
    int deleted = 0;
    int failed = 0;

    try {
      // 1. Wypchnij oczekujące zlecenia lokalne i usunięcia
      final pendingJobs = await _dbService.getPendingSyncJobs();
      for (final job in pendingJobs) {
        try {
          if (job.isDeleted) {
            final eventId = job.googleEventId;
            if (eventId != null && eventId.isNotEmpty) {
              final calId = job.googleCalendarId ?? _selectedCalendarId;
              await _service.deleteJobEvent(
                calendarId: calId,
                eventId: eventId,
              );
              deleted++;
            }
            await _dbService.hardDeleteJob(job.id);
          } else {
            final eventId = await _service.upsertJobEvent(
              job,
              calendarId: _selectedCalendarId,
            );
            await jobProvider.applySyncResult(
              jobId: job.id,
              syncStatus: JobSyncStatus.synced,
              googleEventId: eventId,
              googleCalendarId: _selectedCalendarId,
            );
            pushed++;
          }
        } catch (jobError) {
          failed++;
          debugPrint('Błąd synchronizacji zlecenia ${job.id}: $jobError');
          if (!job.isDeleted) {
            await jobProvider.applySyncResult(
              jobId: job.id,
              syncStatus: JobSyncStatus.error,
            );
          }
        }
      }

      // 2. Pobierz wydarzenia zewnętrzne z Google Calendar (-30 dni do +180 dni)
      final now = DateTime.now();
      _externalEvents = await _service.fetchExternalEvents(
        calendarId: _selectedCalendarId,
        timeMin: now.subtract(const Duration(days: 30)),
        timeMax: now.add(const Duration(days: 180)),
      );
      _rebuildExternalIndex();

      _lastSyncAt = DateTime.now();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLastSync, _lastSyncAt!.toIso8601String());

      _lastStatusMessage = failed > 0
          ? 'Zakończono z błędami ($failed). Wysłano: $pushed, usunięto: $deleted, pobrano wydarzeń: ${_externalEvents.length}.'
          : 'Synchronizacja OK. Wysłano: $pushed, usunięto: $deleted, wydarzeń z Google: ${_externalEvents.length}.';
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> pushSingleJob(Job job, JobProvider jobProvider) async {
    if (!isSignedIn) return;
    try {
      final eventId = await _service.upsertJobEvent(
        job,
        calendarId: _selectedCalendarId,
      );
      await jobProvider.applySyncResult(
        jobId: job.id,
        syncStatus: JobSyncStatus.synced,
        googleEventId: eventId,
        googleCalendarId: _selectedCalendarId,
      );
    } catch (e) {
      debugPrint('Błąd auto-sync zlecenia ${job.id}: $e');
      await jobProvider.applySyncResult(
        jobId: job.id,
        syncStatus: JobSyncStatus.error,
      );
      _lastError = e.toString();
      notifyListeners();
    }
  }

  Future<void> deleteSingleJobIfSynced(Job job) async {
    if (!isSignedIn || !_autoSyncEnabled) return;
    final eventId = job.googleEventId;
    if (eventId == null || eventId.isEmpty) return;

    try {
      await _service.deleteJobEvent(
        calendarId: job.googleCalendarId ?? _selectedCalendarId,
        eventId: eventId,
      );
      await _dbService.hardDeleteJob(job.id);
    } catch (e) {
      debugPrint('Błąd usuwania wydarzenia z Google Calendar: $e');
      _lastError = e.toString();
      notifyListeners();
    }
  }
}
