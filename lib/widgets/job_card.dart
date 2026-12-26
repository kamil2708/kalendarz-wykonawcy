import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/job_model.dart';
import '../screens/job_detail_screen.dart';
import '../services/action_service.dart';

class JobCard extends StatelessWidget {
  final Job job;
  final bool showDate;

  const JobCard({
    super.key,
    required this.job,
    this.showDate = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final timeFormat = DateFormat('HH:mm');
    final dateFormat = DateFormat('dd.MM.yyyy');
    final shortDateFormat = DateFormat('dd.MM');

    final String timeLabel;
    if (job.isMultiDay) {
      timeLabel =
          '${shortDateFormat.format(job.startDateTime)} ${timeFormat.format(job.startDateTime)} → '
          '${shortDateFormat.format(job.endDateTime)} ${timeFormat.format(job.endDateTime)}';
    } else if (showDate) {
      timeLabel =
          '${dateFormat.format(job.startDateTime)} • ${timeFormat.format(job.startDateTime)}–${timeFormat.format(job.endDateTime)}';
    } else {
      timeLabel =
          '${timeFormat.format(job.startDateTime)}–${timeFormat.format(job.endDateTime)}';
    }

    final Color borderColor;
    if (job.isPaid) {
      borderColor = (isDark ? Colors.green.shade400 : Colors.green.shade600)
          .withValues(alpha: 0.45);
    } else if (job.isOverdue) {
      borderColor = theme.colorScheme.error.withValues(alpha: 0.7);
    } else {
      borderColor = (isDark ? Colors.amber.shade300 : Colors.orange.shade700)
          .withValues(alpha: 0.45);
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => JobDetailScreen(jobId: job.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Nagłówek: Godziny i Status płatności
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.access_time_filled_rounded,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            timeLabel,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildPaymentBadge(context),
                ],
              ),
              const SizedBox(height: 8),

              // Tytuł zlecenia
              Text(
                job.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),

              // Klient i szybkie akcje
              if (job.clientName.isNotEmpty || job.clientPhone.isNotEmpty) ...[
                Row(
                  children: [
                    Icon(
                      Icons.person_outline_rounded,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        job.clientName.isNotEmpty
                            ? job.clientName
                            : job.clientPhone,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (job.clientPhone.isNotEmpty) ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.sms_outlined,
                          color: theme.colorScheme.primary,
                          size: 19,
                        ),
                        tooltip: 'Wyślij SMS',
                        onPressed: () =>
                            ActionService.sendSms(context, job.clientPhone),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.phone_in_talk,
                          color: isDark
                              ? Colors.green.shade300
                              : Colors.green.shade700,
                          size: 20,
                        ),
                        tooltip: 'Zadzwoń do klienta',
                        onPressed: () => ActionService.makePhoneCall(
                          context,
                          job.clientPhone,
                        ),
                      ),
                    ],
                  ],
                ),
              ],

              // Lokalizacja
              if (job.location.isNotEmpty) ...[
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        job.location,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.map_outlined,
                        color: isDark
                            ? Colors.lightBlue.shade300
                            : Colors.blue.shade700,
                        size: 20,
                      ),
                      tooltip: 'Otwórz w Mapach',
                      onPressed: () =>
                          ActionService.openMaps(context, job.location),
                    ),
                  ],
                ),
              ],

              const Divider(height: 16),

              // Pasek dolny: ikony przypomnienia/sync + stawka PLN
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      if (job.reminderMinutesBefore > 0) ...[
                        Icon(
                          Icons.notifications_active_outlined,
                          size: 15,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _shortReminderLabel(job.reminderMinutesBefore),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      _buildSyncIcon(theme),
                    ],
                  ),
                  Text(
                    '${job.price.toStringAsFixed(2)} PLN',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSyncIcon(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    switch (job.syncStatus) {
      case JobSyncStatus.synced:
        return Tooltip(
          message: 'Zsynchronizowano z Google Calendar',
          child: Icon(
            Icons.cloud_done_outlined,
            size: 16,
            color: isDark ? Colors.lightBlue.shade300 : Colors.blue.shade700,
          ),
        );
      case JobSyncStatus.error:
        return Tooltip(
          message: 'Błąd synchronizacji z Google Calendar',
          child: Icon(
            Icons.cloud_off_outlined,
            size: 16,
            color: theme.colorScheme.error,
          ),
        );
      case JobSyncStatus.pending:
        return Tooltip(
          message: 'Oczekuje na synchronizację z Google Calendar',
          child: Icon(
            Icons.cloud_upload_outlined,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildPaymentBadge(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (job.isPaid) {
      final fg = isDark ? Colors.green.shade200 : Colors.green.shade900;
      final bg = isDark
          ? Colors.green.withValues(alpha: 0.2)
          : Colors.green.shade50;
      final border = isDark ? Colors.green.shade400 : Colors.green.shade700;
      return _Badge(
        icon: Icons.check_circle,
        label: 'Zapłacone',
        fgColor: fg,
        bgColor: bg,
        borderColor: border,
      );
    }

    if (job.isOverdue) {
      return _Badge(
        icon: Icons.warning_amber_rounded,
        label: 'Zaległe',
        fgColor: theme.colorScheme.onErrorContainer,
        bgColor: theme.colorScheme.errorContainer,
        borderColor: theme.colorScheme.error,
      );
    }

    final fg = isDark ? Colors.amber.shade200 : Colors.orange.shade900;
    final bg = isDark
        ? Colors.amber.withValues(alpha: 0.18)
        : Colors.amber.shade50;
    final border = isDark ? Colors.amber.shade300 : Colors.orange.shade700;
    return _Badge(
      icon: Icons.pending_outlined,
      label: 'Do zapłaty',
      fgColor: fg,
      bgColor: bg,
      borderColor: border,
    );
  }

  String _shortReminderLabel(int minutes) {
    if (minutes < 60) return '$minutes min';
    if (minutes < 1440) return '${minutes ~/ 60} godz.';
    return '${minutes ~/ 1440} d';
  }
}

class _Badge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color fgColor;
  final Color bgColor;
  final Color borderColor;

  const _Badge({
    required this.icon,
    required this.label,
    required this.fgColor,
    required this.bgColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fgColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: fgColor,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
