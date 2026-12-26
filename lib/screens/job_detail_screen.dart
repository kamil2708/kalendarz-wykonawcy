import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/job_model.dart';
import '../providers/google_sync_provider.dart';
import '../providers/job_provider.dart';
import '../services/action_service.dart';
import 'job_form_screen.dart';

class JobDetailScreen extends StatelessWidget {
  final String jobId;

  const JobDetailScreen({super.key, required this.jobId});

  @override
  Widget build(BuildContext context) {
    final jobProvider = context.watch<JobProvider>();
    final syncProvider = context.watch<GoogleSyncProvider>();
    final job = jobProvider.findById(jobId);

    if (job == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Szczegóły zlecenia')),
        body: const Center(
          child: Text('Zlecenie nie zostało znalezione.'),
        ),
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dateFormat = DateFormat('EEEE, d MMMM yyyy', 'pl_PL');
    final shortDateFormat = DateFormat('dd.MM.yyyy');
    final timeFormat = DateFormat('HH:mm');

    final String dateString = job.isMultiDay
        ? '${shortDateFormat.format(job.startDateTime)} – ${shortDateFormat.format(job.endDateTime)}'
        : dateFormat.format(job.startDateTime);
    final String timeString =
        '${timeFormat.format(job.startDateTime)} – ${timeFormat.format(job.endDateTime)}';
    final hourlyRate = job.hourlyRate;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Szczegóły zlecenia'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edytuj zlecenie',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => JobFormScreen(jobToEdit: job),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
            tooltip: 'Usuń zlecenie',
            onPressed: () => _confirmDelete(context, job),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Tytuł, stawka i status
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildStatusChip(context, job),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${job.price.toStringAsFixed(2)} PLN',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          if (hourlyRate != null)
                            Text(
                              '${hourlyRate.toStringAsFixed(0)} zł/godz. (${job.durationHours.toStringAsFixed(1)} h)',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    job.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (job.description.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      job.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (!job.isPaid && job.dueDate != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          job.isOverdue
                              ? Icons.warning_amber_rounded
                              : Icons.event_repeat_outlined,
                          size: 16,
                          color: job.isOverdue
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Termin płatności: ${shortDateFormat.format(job.dueDate!)}'
                          '${job.isOverdue ? " (PO TERMINIE)" : ""}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: job.isOverdue
                                ? theme.colorScheme.error
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Termin i przypomnienie
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.event, color: theme.colorScheme.primary),
              ),
              title: Text(
                dateString,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Godziny: $timeString\n'
                'Przypomnienie: ${_getReminderLabel(job.reminderMinutesBefore)}',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 14),

          // Google Calendar status + ręczne wysłanie
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              leading: Icon(
                _syncIconData(job.syncStatus),
                color: _syncIconColor(theme, job.syncStatus),
              ),
              title: Text(_syncLabel(job.syncStatus)),
              subtitle: Text(
                syncProvider.isSignedIn
                    ? 'Kalendarz: ${syncProvider.selectedCalendarName}'
                    : 'Połącz konto Google w Ustawieniach, aby synchronizować.',
              ),
              trailing: syncProvider.isSignedIn
                  ? IconButton(
                      icon: const Icon(Icons.sync_rounded),
                      tooltip: 'Wyślij to zlecenie do Google Calendar',
                      onPressed: () async {
                        await syncProvider.pushSingleJob(job, jobProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                syncProvider.lastError ??
                                    'Zsynchronizowano z Google Calendar.',
                              ),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 14),

          // Klient i szybki kontakt
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Klient',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          job.clientName.isNotEmpty
                              ? job.clientName
                              : 'Brak danych klienta',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (job.clientPhone.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.copy, size: 18),
                          tooltip: 'Kopiuj numer telefonu',
                          onPressed: () => ActionService.copyToClipboard(
                            context,
                            job.clientPhone,
                            'numer telefonu',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: job.clientPhone.isNotEmpty
                            ? () => ActionService.makePhoneCall(
                                  context,
                                  job.clientPhone,
                                )
                            : null,
                        icon: const Icon(Icons.phone, size: 18),
                        label: Text(
                          job.clientPhone.isNotEmpty
                              ? job.clientPhone
                              : 'Brak tel.',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark
                              ? Colors.green.shade300
                              : Colors.green.shade800,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: job.clientPhone.isNotEmpty
                            ? () => ActionService.sendSms(
                                  context,
                                  job.clientPhone,
                                  body: 'Dzień dobry, kontaktuję się w sprawie zlecenia: ${job.title}.',
                                )
                            : null,
                        icon: const Icon(Icons.sms_outlined, size: 18),
                        label: const Text('SMS'),
                      ),
                      OutlinedButton.icon(
                        onPressed: job.clientEmail.isNotEmpty
                            ? () => ActionService.sendEmail(
                                  context,
                                  job.clientEmail,
                                  subject: 'Zlecenie: ${job.title}',
                                )
                            : null,
                        icon: const Icon(Icons.email_outlined, size: 18),
                        label: Text(
                          job.clientEmail.isNotEmpty ? 'E-mail' : 'Brak maila',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Lokalizacja i Nawigacja
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Lokalizacja',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      if (job.location.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.copy, size: 18),
                          tooltip: 'Kopiuj adres',
                          onPressed: () => ActionService.copyToClipboard(
                            context,
                            job.location,
                            'adres',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    job.location.isNotEmpty
                        ? job.location
                        : 'Brak podanej lokalizacji',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: job.location.isNotEmpty
                          ? () => ActionService.openMaps(context, job.location)
                          : null,
                      icon: const Icon(Icons.directions_outlined),
                      label: const Text('Otwórz w Google Maps / Nawigacji'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Zmiana statusu płatności
          OutlinedButton.icon(
            onPressed: () async {
              try {
                final updated = await jobProvider.togglePaymentStatus(job);
                if (syncProvider.isSignedIn && syncProvider.autoSyncEnabled) {
                  await syncProvider.pushSingleJob(updated, jobProvider);
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Nie udało się zmienić statusu: $e'),
                    ),
                  );
                }
              }
            },
            icon: Icon(
              job.isPaid
                  ? Icons.undo_rounded
                  : Icons.check_circle_outline_rounded,
            ),
            label: Text(
              job.isPaid
                  ? 'Oznacz jako: Do zapłaty'
                  : 'Oznacz jako: Zapłacone',
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              foregroundColor: job.isPaid
                  ? (isDark ? Colors.amber.shade200 : Colors.orange.shade900)
                  : (isDark ? Colors.green.shade300 : Colors.green.shade800),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildStatusChip(BuildContext context, Job job) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (job.isPaid) {
      final fg = isDark ? Colors.green.shade200 : Colors.green.shade900;
      return Chip(
        avatar: Icon(Icons.check_circle, color: fg, size: 18),
        label: Text(
          'Zapłacone',
          style: TextStyle(color: fg, fontWeight: FontWeight.bold),
        ),
        backgroundColor: isDark
            ? Colors.green.withValues(alpha: 0.2)
            : Colors.green.shade50,
        side: BorderSide(
          color: isDark ? Colors.green.shade400 : Colors.green.shade600,
        ),
      );
    }

    if (job.isOverdue) {
      return Chip(
        avatar: Icon(
          Icons.warning_amber_rounded,
          color: theme.colorScheme.onErrorContainer,
          size: 18,
        ),
        label: Text(
          'Zaległe',
          style: TextStyle(
            color: theme.colorScheme.onErrorContainer,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: theme.colorScheme.errorContainer,
        side: BorderSide(color: theme.colorScheme.error),
      );
    }

    final fg = isDark ? Colors.amber.shade200 : Colors.orange.shade900;
    return Chip(
      avatar: Icon(Icons.pending_outlined, color: fg, size: 18),
      label: Text(
        'Do zapłaty',
        style: TextStyle(color: fg, fontWeight: FontWeight.bold),
      ),
      backgroundColor: isDark
          ? Colors.amber.withValues(alpha: 0.18)
          : Colors.amber.shade50,
      side: BorderSide(
        color: isDark ? Colors.amber.shade300 : Colors.orange.shade700,
      ),
    );
  }

  IconData _syncIconData(String status) {
    switch (status) {
      case JobSyncStatus.synced:
        return Icons.cloud_done_outlined;
      case JobSyncStatus.error:
        return Icons.cloud_off_outlined;
      case JobSyncStatus.pending:
        return Icons.cloud_upload_outlined;
      default:
        return Icons.cloud_queue_outlined;
    }
  }

  Color _syncIconColor(ThemeData theme, String status) {
    final isDark = theme.brightness == Brightness.dark;
    switch (status) {
      case JobSyncStatus.synced:
        return isDark ? Colors.lightBlue.shade300 : Colors.blue.shade700;
      case JobSyncStatus.error:
        return theme.colorScheme.error;
      default:
        return theme.colorScheme.onSurfaceVariant;
    }
  }

  String _syncLabel(String status) {
    switch (status) {
      case JobSyncStatus.synced:
        return 'Zsynchronizowano z Google Calendar';
      case JobSyncStatus.error:
        return 'Błąd synchronizacji z Google Calendar';
      case JobSyncStatus.pending:
        return 'Oczekuje na synchronizację';
      default:
        return 'Tylko lokalnie';
    }
  }

  String _getReminderLabel(int minutes) {
    if (minutes <= 0) return 'Brak powiadomienia';
    if (minutes < 60) return '$minutes minut wcześniej';
    if (minutes == 60) return '1 godzina wcześniej';
    if (minutes < 1440) return '${minutes ~/ 60} godziny wcześniej';
    return '${minutes ~/ 1440} dzień wcześniej';
  }

  void _confirmDelete(BuildContext context, Job job) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usunąć zlecenie?'),
        content: Text(
          'Czy na pewno chcesz usunąć zlecenie "${job.title}"? Ta operacja jest nieodwracalna.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () async {
              final jobProvider = context.read<JobProvider>();
              final syncProvider = context.read<GoogleSyncProvider>();
              try {
                await jobProvider.deleteJob(job);
                await syncProvider.deleteSingleJobIfSynced(job);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Zlecenie zostało usunięte')),
                  );
                }
              } catch (e) {
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Błąd usuwania: $e')),
                  );
                }
              }
            },
            child: const Text('Usuń'),
          ),
        ],
      ),
    );
  }
}
