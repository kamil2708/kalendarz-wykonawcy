import 'package:flutter_test/flutter_test.dart';
import 'package:freelancer_calendar/models/job_model.dart';

void main() {
  group('Job model', () {
    test('generateNotificationId is deterministic and positive 31-bit', () {
      const id = 'test-job-uuid-1234';
      final first = Job.generateNotificationId(id);
      final second = Job.generateNotificationId(id);
      expect(first, equals(second));
      expect(first, greaterThan(0));
      expect(first, lessThanOrEqualTo(0x7fffffff));
    });

    test('occursOnDay handles multi-day jobs and exclusive midnight end', () {
      final job = Job(
        id: 'multi-1',
        title: 'Remont hali',
        description: '',
        startDateTime: DateTime(2026, 12, 26, 8, 0),
        endDateTime: DateTime(2026, 12, 29, 0, 0),
        location: 'Podwilk',
        clientName: 'Jan Kowalski',
        clientPhone: '',
        clientEmail: '',
        price: 3000,
        isPaid: false,
        reminderMinutesBefore: 60,
      );

      expect(job.isMultiDay, isTrue);
      expect(job.occursOnDay(DateTime(2026, 12, 25)), isFalse);
      expect(job.occursOnDay(DateTime(2026, 12, 26)), isTrue);
      expect(job.occursOnDay(DateTime(2026, 12, 27)), isTrue);
      expect(job.occursOnDay(DateTime(2026, 12, 28)), isTrue);
      expect(job.occursOnDay(DateTime(2026, 12, 29)), isFalse);
    });

    test('toMap and fromMap preserve Google Calendar and payment fields', () {
      final due = DateTime(2027, 1, 10);
      final job = Job(
        id: 'sync-1',
        title: 'Serwis',
        description: 'Przegląd',
        startDateTime: DateTime(2026, 12, 26, 9, 0),
        endDateTime: DateTime(2026, 12, 26, 11, 0),
        location: 'Kraków',
        clientName: 'Firma ABC',
        clientPhone: '500600700',
        clientEmail: 'a@b.pl',
        price: 400,
        isPaid: false,
        dueDate: due,
        reminderMinutesBefore: 30,
        googleEventId: 'evt_123',
        googleCalendarId: 'primary',
        syncStatus: JobSyncStatus.synced,
      );

      final restored = Job.fromMap(job.toMap());
      expect(restored.id, job.id);
      expect(restored.notificationId, job.notificationId);
      expect(restored.dueDate, due);
      expect(restored.googleEventId, 'evt_123');
      expect(restored.googleCalendarId, 'primary');
      expect(restored.syncStatus, JobSyncStatus.synced);
      expect(restored.hourlyRate, closeTo(200, 0.001));
    });
  });
}
