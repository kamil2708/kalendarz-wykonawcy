import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/job_model.dart';
import '../providers/job_provider.dart';
import '../services/action_service.dart';
import 'job_form_screen.dart';

class JobDetailScreen extends StatelessWidget {
  final String jobId;

  const JobDetailScreen({super.key, required this.jobId});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<JobProvider>(context);
    final jobs = provider.jobs.where((j) => j.id == jobId);

    if (jobs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Szczegóły zlecenia')),
        body: const Center(
          child: Text('Zlecenie nie zostało znalezione.'),
        ),
      );
    }

    final job = jobs.first;
    final theme = Theme.of(context);
    final dateFormat = DateFormat('EEEE, d MMMM yyyy', 'pl_PL');
    final timeFormat = DateFormat('HH:mm');

    final String dateString = dateFormat.format(job.startDateTime);
    final String timeString =
        '${timeFormat.format(job.startDateTime)} - ${timeFormat.format(job.endDateTime)}';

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
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Usuń zlecenie',
            onPressed: () => _confirmDelete(context, job),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Tytuł i status
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(18.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildStatusChip(job.isPaid),
                      Text(
                        '${job.price.toStringAsFixed(2)} PLN',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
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
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Sekcja: Data i Godzina
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                'Godziny: $timeString\nPrzypomnienie: ${_getReminderLabel(job.reminderMinutesBefore)}',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 16),

          // Sekcja: Klient i szybki kontakt
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                  const SizedBox(height: 10),
                  Text(
                    job.clientName.isNotEmpty ? job.clientName : 'Brak danych klienta',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: job.clientPhone.isNotEmpty
                              ? () => ActionService.makePhoneCall(context, job.clientPhone)
                              : null,
                          icon: const Icon(Icons.phone),
                          label: Text(
                            job.clientPhone.isNotEmpty ? job.clientPhone : 'Brak tel.',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.green.shade700,
                            side: BorderSide(
                              color: job.clientPhone.isNotEmpty
                                  ? Colors.green.shade700
                                  : Colors.grey.shade300,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: job.clientEmail.isNotEmpty
                              ? () => ActionService.sendEmail(context, job.clientEmail,
                                  subject: 'Zlecenie: ${job.title}')
                              : null,
                          icon: const Icon(Icons.email),
                          label: Text(
                            job.clientEmail.isNotEmpty ? 'Napisz e-mail' : 'Brak maila',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Sekcja: Lokalizacja i Nawigacja
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lokalizacja',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    job.location.isNotEmpty ? job.location : 'Brak podanej lokalizacji',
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
          const SizedBox(height: 24),

          // Przycisk zmiany statusu płatności
          OutlinedButton.icon(
            onPressed: () async {
              await provider.togglePaymentStatus(job);
            },
            icon: Icon(
              job.isPaid ? Icons.undo_rounded : Icons.check_circle_outline_rounded,
            ),
            label: Text(
              job.isPaid ? 'Oznacz jako: Do zapłaty' : 'Oznacz jako: Zapłacone',
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              foregroundColor: job.isPaid ? Colors.amber.shade900 : Colors.green.shade800,
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildStatusChip(bool isPaid) {
    if (isPaid) {
      return Chip(
        avatar: const Icon(Icons.check_circle, color: Colors.green, size: 18),
        label: const Text(
          'Zapłacone',
          style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.green.shade50,
        side: BorderSide(color: Colors.green.shade300),
      );
    }
    return Chip(
      avatar: const Icon(Icons.pending, color: Colors.amber, size: 18),
      label: const Text(
        'Do zapłaty',
        style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold),
      ),
      backgroundColor: Colors.amber.shade50,
      side: BorderSide(color: Colors.amber.shade400),
    );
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
        content: Text('Czy na pewno chcesz usunąć zlecenie "${job.title}"? Ta operacja jest nieodwracalna.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              final provider = Provider.of<JobProvider>(context, listen: false);
              await provider.deleteJob(job.id);
              if (ctx.mounted) {
                Navigator.pop(ctx); // dialog
              }
              if (context.mounted) {
                Navigator.pop(context); // ekran
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Zlecenie zostało usunięte')),
                );
              }
            },
            child: const Text('Usuń'),
          ),
        ],
      ),
    );
  }
}
