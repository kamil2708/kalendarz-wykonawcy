import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as gcal;
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import '../models/google_calendar_event_item.dart';
import '../models/job_model.dart';
import 'notification_service.dart';

class GoogleCalendarException implements Exception {
  final String message;
  const GoogleCalendarException(this.message);

  @override
  String toString() => message;
}

class GoogleCalendarService {
  static final GoogleCalendarService instance =
      GoogleCalendarService._internal();

  /// Web Client ID przekazywany w trakcie buildu przez:
  /// --dart-define=GOOGLE_WEB_CLIENT_ID=xxx.apps.googleusercontent.com
  static const String envWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  static const String _jobIdExtendedPropertyKey = 'freelancer_job_id';
  static const List<String> _scopes = <String>[
    gcal.CalendarApi.calendarScope,
  ];

  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  GoogleSignInAccount? _currentAccount;
  bool _initialized = false;

  GoogleCalendarService._internal();

  bool get isConfigured => envWebClientId.trim().isNotEmpty;
  GoogleSignInAccount? get currentAccount => _currentAccount;
  bool get isSignedIn => _currentAccount != null;

  Future<void> initialize() async {
    if (_initialized || !isConfigured) return;
    try {
      await _googleSignIn.initialize(
        serverClientId: envWebClientId.trim(),
      );
      _initialized = true;
    } catch (e) {
      debugPrint('Błąd inicjalizacji Google Sign-In: $e');
    }
  }

  Future<GoogleSignInAccount?> attemptRestoreSession() async {
    if (!isConfigured) return null;
    await initialize();
    if (!_initialized) return null;

    try {
      final result = _googleSignIn.attemptLightweightAuthentication();
      final account = result != null ? await result : null;
      _currentAccount = account;
      return account;
    } catch (e) {
      debugPrint('Nie udało się automatycznie przywrócić sesji Google: $e');
      return null;
    }
  }

  Future<GoogleSignInAccount> signIn() async {
    if (!isConfigured) {
      throw const GoogleCalendarException(
        'Brak konfiguracji GOOGLE_WEB_CLIENT_ID. Dodaj sekret '
        'GOOGLE_WEB_CLIENT_ID w GitHub Secrets i przebuduj APK.',
      );
    }

    await initialize();
    if (!_initialized) {
      throw const GoogleCalendarException(
        'Nie udało się zainicjować logowania Google.',
      );
    }

    try {
      final account = await _googleSignIn.authenticate();
      // Od razu poproś o uprawnienie do Google Calendar API
      await account.authorizationClient.authorizeScopes(_scopes);
      _currentAccount = account;
      return account;
    } on GoogleSignInException catch (e) {
      throw GoogleCalendarException(_mapSignInError(e));
    } catch (e) {
      throw GoogleCalendarException('Błąd logowania Google: $e');
    }
  }

  Future<void> signOut() async {
    _currentAccount = null;
    if (!_initialized) return;
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('Błąd wylogowania Google: $e');
    }
  }

  Future<void> disconnect() async {
    _currentAccount = null;
    if (!_initialized) return;
    try {
      await _googleSignIn.disconnect();
    } catch (e) {
      debugPrint('Błąd odłączania konta Google: $e');
    }
  }

  Future<List<GoogleCalendarSummary>> listCalendars() async {
    return _withCalendarApi((api) async {
      final result = await api.calendarList.list(
        minAccessRole: 'writer',
      );
      final items = result.items ?? [];
      final summaries = items
          .where((cal) => cal.id != null && cal.id!.isNotEmpty)
          .map(
            (cal) => GoogleCalendarSummary(
              id: cal.id!,
              name: cal.summaryOverride ?? cal.summary ?? cal.id!,
              isPrimary: cal.primary ?? false,
            ),
          )
          .toList();
      summaries.sort((a, b) {
        if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      return summaries;
    });
  }

  /// Tworzy lub aktualizuje wydarzenie w Google Calendar dla podanego zlecenia.
  /// Zwraca ID wydarzenia w Google Calendar.
  Future<String> upsertJobEvent(
    Job job, {
    required String calendarId,
  }) async {
    return _withCalendarApi((api) async {
      final tzName = NotificationService.instance.localTimezoneName;
      final event = _buildEventFromJob(job, tzName);

      final existingEventId = job.googleEventId;
      if (existingEventId != null &&
          existingEventId.isNotEmpty &&
          job.googleCalendarId == calendarId) {
        try {
          final updated = await api.events.patch(
            event,
            calendarId,
            existingEventId,
          );
          if (updated.id != null && updated.id!.isNotEmpty) {
            return updated.id!;
          }
        } on gcal.DetailedApiRequestError catch (e) {
          // Jeśli wydarzenie zostało usunięte po stronie Google, utwórz je ponownie
          if (e.status != 404 && e.status != 410) {
            rethrow;
          }
        }
      }

      final created = await api.events.insert(event, calendarId);
      final createdId = created.id;
      if (createdId == null || createdId.isEmpty) {
        throw const GoogleCalendarException(
          'Google Calendar nie zwrócił ID utworzonego wydarzenia.',
        );
      }
      return createdId;
    });
  }

  Future<void> deleteJobEvent({
    required String calendarId,
    required String eventId,
  }) async {
    if (eventId.isEmpty) return;
    await _withCalendarApi((api) async {
      try {
        await api.events.delete(calendarId, eventId);
      } on gcal.DetailedApiRequestError catch (e) {
        if (e.status == 404 || e.status == 410) {
          return; // Wydarzenie już nie istnieje w Google Calendar
        }
        rethrow;
      }
    });
  }

  /// Pobiera wydarzenia zewnętrzne z Google Calendar (pomija te utworzone przez aplikację).
  Future<List<GoogleCalendarEventItem>> fetchExternalEvents({
    required String calendarId,
    required DateTime timeMin,
    required DateTime timeMax,
  }) async {
    return _withCalendarApi((api) async {
      final response = await api.events.list(
        calendarId,
        timeMin: timeMin.toUtc(),
        timeMax: timeMax.toUtc(),
        singleEvents: true,
        orderBy: 'startTime',
        maxResults: 250,
      );

      final items = response.items ?? [];
      final externalEvents = <GoogleCalendarEventItem>[];

      for (final event in items) {
        if (event.status == 'cancelled' || event.id == null) continue;

        final linkedJobId =
            event.extendedProperties?.private?[_jobIdExtendedPropertyKey];
        if (linkedJobId != null && linkedJobId.isNotEmpty) {
          continue; // To już jest lokalne zlecenie w aplikacji
        }

        final startDt = event.start?.dateTime?.toLocal() ?? event.start?.date;
        final endDt = event.end?.dateTime?.toLocal() ?? event.end?.date;
        if (startDt == null || endDt == null) continue;

        final isAllDay = event.start?.dateTime == null && event.start?.date != null;

        externalEvents.add(
          GoogleCalendarEventItem(
            id: event.id!,
            calendarId: calendarId,
            summary: (event.summary ?? '(Bez tytułu)').trim(),
            description: (event.description ?? '').trim(),
            location: (event.location ?? '').trim(),
            startDateTime: startDt,
            endDateTime: endDt,
            isAllDay: isAllDay,
            htmlLink: event.htmlLink,
          ),
        );
      }

      return externalEvents;
    });
  }

  gcal.Event _buildEventFromJob(Job job, String timeZoneId) {
    final lines = <String>[];
    if (job.description.trim().isNotEmpty) {
      lines.add(job.description.trim());
      lines.add('');
    }
    if (job.clientName.trim().isNotEmpty) {
      lines.add('Klient: ${job.clientName.trim()}');
    }
    if (job.clientPhone.trim().isNotEmpty) {
      lines.add('Telefon: ${job.clientPhone.trim()}');
    }
    if (job.clientEmail.trim().isNotEmpty) {
      lines.add('E-mail: ${job.clientEmail.trim()}');
    }
    lines.add('Stawka: ${job.price.toStringAsFixed(2)} PLN');
    final statusLabel = job.isPaid
        ? 'Zapłacone'
        : (job.isOverdue ? 'Zaległe' : 'Do zapłaty');
    lines.add('Status płatności: $statusLabel');
    if (job.dueDate != null) {
      final d = job.dueDate!;
      lines.add(
        'Termin płatności: ${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}',
      );
    }

    final reminders = job.reminderMinutesBefore > 0
        ? gcal.EventReminders(
            useDefault: false,
            overrides: [
              gcal.EventReminder(
                method: 'popup',
                minutes: job.reminderMinutesBefore,
              ),
            ],
          )
        : gcal.EventReminders(
            useDefault: false,
            overrides: [],
          );

    return gcal.Event(
      summary: job.title,
      location: job.location.trim().isNotEmpty ? job.location.trim() : null,
      description: lines.join('\n'),
      start: gcal.EventDateTime(
        dateTime: job.startDateTime.toUtc(),
        timeZone: timeZoneId,
      ),
      end: gcal.EventDateTime(
        dateTime: job.endDateTime.toUtc(),
        timeZone: timeZoneId,
      ),
      reminders: reminders,
      extendedProperties: gcal.EventExtendedProperties(
        private: {_jobIdExtendedPropertyKey: job.id},
      ),
    );
  }

  Future<T> _withCalendarApi<T>(
    Future<T> Function(gcal.CalendarApi api) action,
  ) async {
    final account = _currentAccount;
    if (account == null) {
      throw const GoogleCalendarException(
        'Nie jesteś zalogowany do konta Google.',
      );
    }

    try {
      final authorization =
          await account.authorizationClient.authorizationForScopes(_scopes) ??
              await account.authorizationClient.authorizeScopes(_scopes);
      final authClient = authorization.authClient(scopes: _scopes);
      try {
        final api = gcal.CalendarApi(authClient);
        return await action(api);
      } finally {
        authClient.close();
      }
    } on GoogleSignInException catch (e) {
      throw GoogleCalendarException(_mapSignInError(e));
    } on gcal.DetailedApiRequestError catch (e) {
      if (e.status == 401 || e.status == 403) {
        throw GoogleCalendarException(
          'Brak uprawnień do Google Calendar API (${e.status}). '
          'Sprawdź czy API jest włączone w Google Cloud Console i zaloguj się ponownie.',
        );
      }
      throw GoogleCalendarException(
        'Błąd Google Calendar API (${e.status}): ${e.message ?? "nieznany błąd"}',
      );
    }
  }

  String _mapSignInError(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.canceled:
        return 'Logowanie zostało anulowane.';
      case GoogleSignInExceptionCode.interrupted:
        return 'Logowanie zostało przerwane. Spróbuj ponownie.';
      case GoogleSignInExceptionCode.clientConfigurationError:
        return 'Błąd konfiguracji OAuth (sprawdź SHA-1 release i GOOGLE_WEB_CLIENT_ID w Google Cloud Console).';
      default:
        return e.description ?? 'Błąd autoryzacji Google (${e.code.name}).';
    }
  }
}
