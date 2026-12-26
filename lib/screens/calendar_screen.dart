import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import '../models/google_calendar_event_item.dart';
import '../models/job_model.dart';
import '../providers/google_sync_provider.dart';
import '../providers/job_provider.dart';
import '../services/action_service.dart';
import '../widgets/job_card.dart';
import 'job_form_screen.dart';
import 'settings_screen.dart';
import 'upcoming_jobs_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  bool _showSearch = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Consumer2<JobProvider, GoogleSyncProvider>(
      builder: (context, jobProvider, syncProvider, child) {
        final selectedDay = jobProvider.selectedDay;
        final focusedDay = jobProvider.focusedDay;
        final jobsForDay = jobProvider.getFilteredJobsForDay(selectedDay);
        final googleEventsForDay =
            syncProvider.getExternalEventsForDay(selectedDay);
        final summary = jobProvider.getMonthlySummary(focusedDay);

        return Scaffold(
          appBar: AppBar(
            title: _showSearch
                ? TextField(
                    controller: _searchController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Szukaj klienta, zlecenia, adresu...',
                      border: InputBorder.none,
                    ),
                    onChanged: jobProvider.setSearchQuery,
                  )
                : const Text('Kalendarz Wykonawcy'),
            actions: [
              IconButton(
                icon: Icon(_showSearch ? Icons.close : Icons.search),
                tooltip: _showSearch ? 'Zamknij wyszukiwanie' : 'Szukaj',
                onPressed: () {
                  setState(() {
                    _showSearch = !_showSearch;
                    if (!_showSearch) {
                      _searchController.clear();
                      jobProvider.setSearchQuery('');
                    }
                  });
                },
              ),
              if (syncProvider.isSignedIn)
                IconButton(
                  icon: syncProvider.isSyncing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded),
                  tooltip: 'Synchronizuj z Google Calendar',
                  onPressed: syncProvider.isSyncing
                      ? null
                      : () async {
                          await syncProvider.syncNow(jobProvider);
                          if (context.mounted) {
                            final msg = syncProvider.lastError ??
                                syncProvider.lastStatusMessage;
                            if (msg != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(msg),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          }
                        },
                ),
              IconButton(
                icon: const Icon(Icons.playlist_play_rounded),
                tooltip: 'Nadchodzące zlecenia',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const UpcomingJobsScreen(),
                    ),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.today_outlined),
                tooltip: 'Dzisiaj',
                onPressed: () {
                  final now = DateTime.now();
                  jobProvider.setSelectedDay(now);
                  jobProvider.setFocusedDay(now);
                },
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Ustawienia i Google Calendar',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SettingsScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
          body: jobProvider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    if (jobProvider.errorMessage != null)
                      MaterialBanner(
                        backgroundColor: theme.colorScheme.errorContainer,
                        content: Text(
                          jobProvider.errorMessage!,
                          style: TextStyle(
                            color: theme.colorScheme.onErrorContainer,
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => jobProvider.loadJobs(),
                            child: const Text('Ponów'),
                          ),
                        ],
                      ),

                    // Podsumowanie finansowe aktualnego miesiąca
                    _MonthlySummaryBar(summary: summary, month: focusedDay),

                    // Interaktywny kalendarz TableCalendar
                    Card(
                      margin: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                      elevation: 0.5,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: TableCalendar<Object>(
                        locale: 'pl_PL',
                        firstDay: DateTime.utc(2022, 1, 1),
                        lastDay: DateTime.utc(2035, 12, 31),
                        focusedDay: focusedDay,
                        calendarFormat: _calendarFormat,
                        availableCalendarFormats: const {
                          CalendarFormat.month: 'Miesiąc',
                          CalendarFormat.twoWeeks: '2 Tyg.',
                          CalendarFormat.week: 'Tydzień',
                        },
                        startingDayOfWeek: StartingDayOfWeek.monday,
                        selectedDayPredicate: (day) =>
                            isSameDay(selectedDay, day),
                        onDaySelected: (newSelectedDay, newFocusedDay) {
                          jobProvider.setSelectedDay(newSelectedDay);
                          jobProvider.setFocusedDay(newFocusedDay);
                        },
                        onFormatChanged: (format) {
                          setState(() {
                            _calendarFormat = format;
                          });
                        },
                        onPageChanged: (newFocusedDay) {
                          jobProvider.setFocusedDay(newFocusedDay);
                        },
                        eventLoader: (day) {
                          final jobs = jobProvider.getJobsForDay(day);
                          final gEvents =
                              syncProvider.getExternalEventsForDay(day);
                          return <Object>[...jobs, ...gEvents];
                        },
                        calendarBuilders: CalendarBuilders<Object>(
                          markerBuilder: (context, day, events) {
                            if (events.isEmpty) return const SizedBox.shrink();

                            final dots = <Color>[];
                            for (final e in events) {
                              if (dots.length >= 4) break;
                              if (e is Job) {
                                if (e.isPaid) {
                                  dots.add(isDark
                                      ? Colors.green.shade300
                                      : Colors.green.shade700);
                                } else if (e.isOverdue) {
                                  dots.add(theme.colorScheme.error);
                                } else {
                                  dots.add(isDark
                                      ? Colors.amber.shade300
                                      : Colors.orange.shade700);
                                }
                              } else if (e is GoogleCalendarEventItem) {
                                dots.add(isDark
                                    ? Colors.lightBlue.shade300
                                    : Colors.blue.shade600);
                              }
                            }

                            return Positioned(
                              bottom: 4,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: dots
                                    .map(
                                      (color) => Container(
                                        width: 6,
                                        height: 6,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            );
                          },
                        ),
                        calendarStyle: CalendarStyle(
                          todayDecoration: BoxDecoration(
                            color:
                                theme.colorScheme.primary.withValues(alpha: 0.25),
                            shape: BoxShape.circle,
                          ),
                          todayTextStyle: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                          selectedDecoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                          selectedTextStyle: TextStyle(
                            color: theme.colorScheme.onPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                          markersMaxCount: 4,
                        ),
                        headerStyle: HeaderStyle(
                          formatButtonVisible: true,
                          titleCentered: true,
                          formatButtonShowsNext: false,
                          headerPadding:
                              const EdgeInsets.symmetric(vertical: 6),
                          formatButtonDecoration: BoxDecoration(
                            border:
                                Border.all(color: theme.colorScheme.primary),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          formatButtonTextStyle: TextStyle(
                            color: theme.colorScheme.primary,
                            fontSize: 12,
                          ),
                          titleTextStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),

                    // Filtry statusu płatności
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          _FilterChipItem(
                            label: 'Wszystkie',
                            selected:
                                jobProvider.statusFilter == JobStatusFilter.all,
                            onSelected: () =>
                                jobProvider.setStatusFilter(JobStatusFilter.all),
                          ),
                          _FilterChipItem(
                            label: 'Do zapłaty',
                            selected: jobProvider.statusFilter ==
                                JobStatusFilter.unpaid,
                            onSelected: () => jobProvider
                                .setStatusFilter(JobStatusFilter.unpaid),
                          ),
                          _FilterChipItem(
                            label: 'Zapłacone',
                            selected: jobProvider.statusFilter ==
                                JobStatusFilter.paid,
                            onSelected: () => jobProvider
                                .setStatusFilter(JobStatusFilter.paid),
                          ),
                          _FilterChipItem(
                            label: 'Zaległe',
                            selected: jobProvider.statusFilter ==
                                JobStatusFilter.overdue,
                            onSelected: () => jobProvider
                                .setStatusFilter(JobStatusFilter.overdue),
                          ),
                        ],
                      ),
                    ),

                    // Nagłówek wybranego dnia
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 4.0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              DateFormat('EEEE, d MMMM yyyy', 'pl_PL')
                                  .format(selectedDay),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            'Zlecenia: ${jobsForDay.length}'
                            '${googleEventsForDay.isNotEmpty ? " • Google: ${googleEventsForDay.length}" : ""}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Divider(height: 1),

                    // Lista zleceń + wydarzeń zewnętrznych z Google Calendar
                    Expanded(
                      child: (jobsForDay.isEmpty && googleEventsForDay.isEmpty)
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.event_available,
                                      size: 48,
                                      color: theme.colorScheme.outline,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      jobProvider.searchQuery.isNotEmpty ||
                                              jobProvider.statusFilter !=
                                                  JobStatusFilter.all
                                          ? 'Brak zleceń pasujących do filtra'
                                          : 'Brak zleceń w tym dniu',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    if (jobProvider.searchQuery.isNotEmpty ||
                                        jobProvider.statusFilter !=
                                            JobStatusFilter.all) ...[
                                      const SizedBox(height: 8),
                                      TextButton(
                                        onPressed: () {
                                          _searchController.clear();
                                          jobProvider.clearFilters();
                                        },
                                        child: const Text('Wyczyść filtry'),
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Kliknij przycisk poniżej, aby dodać zlecenie.',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            )
                          : ListView(
                              padding:
                                  const EdgeInsets.only(top: 4, bottom: 88),
                              children: [
                                for (final job in jobsForDay)
                                  JobCard(job: job, showDate: false),
                                if (googleEventsForDay.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      10,
                                      16,
                                      4,
                                    ),
                                    child: Text(
                                      'Wydarzenia z Google Calendar',
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        color: isDark
                                            ? Colors.lightBlue.shade300
                                            : Colors.blue.shade700,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  for (final event in googleEventsForDay)
                                    _GoogleEventCard(event: event),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => JobFormScreen(
                    initialDate: selectedDay,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.add_task_rounded),
            label: const Text('Dodaj zlecenie'),
          ),
        );
      },
    );
  }
}

class _MonthlySummaryBar extends StatelessWidget {
  final MonthlySummary summary;
  final DateTime month;

  const _MonthlySummaryBar({required this.summary, required this.month});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final monthLabel = DateFormat('LLLL yyyy', 'pl_PL').format(month);

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SummaryMetric(
              label: monthLabel,
              value: '${summary.total.toStringAsFixed(0)} zł',
              subLabel: '${summary.count} zlec.',
              color: theme.colorScheme.primary,
            ),
          ),
          _VerticalDivider(),
          Expanded(
            child: _SummaryMetric(
              label: 'Zapłacone',
              value: '${summary.paid.toStringAsFixed(0)} zł',
              color: isDark ? Colors.green.shade300 : Colors.green.shade800,
            ),
          ),
          _VerticalDivider(),
          Expanded(
            child: _SummaryMetric(
              label: summary.overdue > 0 ? 'Do zapł. (zaległe)' : 'Do zapłaty',
              value: '${summary.unpaid.toStringAsFixed(0)} zł',
              color: summary.overdue > 0
                  ? theme.colorScheme.error
                  : (isDark ? Colors.amber.shade200 : Colors.orange.shade900),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final String label;
  final String value;
  final String? subLabel;
  final Color color;

  const _SummaryMetric({
    required this.label,
    required this.value,
    this.subLabel,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Row(
          children: [
            Flexible(
              child: Text(
                value,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (subLabel != null) ...[
              const SizedBox(width: 4),
              Text(
                subLabel!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => onSelected(),
      ),
    );
  }
}

class _GoogleEventCard extends StatelessWidget {
  final GoogleCalendarEventItem event;

  const _GoogleEventCard({required this.event});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? Colors.lightBlue.shade300 : Colors.blue.shade700;
    final timeFormat = DateFormat('HH:mm');
    final timeText = event.isAllDay
        ? 'Cały dzień'
        : '${timeFormat.format(event.startDateTime)}–${timeFormat.format(event.endDateTime)}';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      elevation: 0,
      color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accent.withValues(alpha: 0.45)),
      ),
      child: ListTile(
        leading: Icon(Icons.event_note_rounded, color: accent),
        title: Text(
          event.summary,
          style: const TextStyle(fontWeight: FontWeight.w600),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          event.location.isNotEmpty
              ? '$timeText • ${event.location}'
              : timeText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: (event.htmlLink != null && event.htmlLink!.isNotEmpty)
            ? IconButton(
                icon: Icon(Icons.open_in_new, color: accent, size: 20),
                tooltip: 'Otwórz w Google Calendar',
                onPressed: () =>
                    ActionService.openExternalUrl(context, event.htmlLink!),
              )
            : null,
      ),
    );
  }
}
