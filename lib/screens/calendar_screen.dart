import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import '../models/job_model.dart';
import '../providers/job_provider.dart';
import '../widgets/job_card.dart';
import 'job_form_screen.dart';
import 'upcoming_jobs_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Consumer<JobProvider>(
      builder: (context, provider, child) {
        final selectedDay = provider.selectedDay;
        final focusedDay = provider.focusedDay;
        final jobsForSelectedDay = provider.getJobsForDay(selectedDay);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Kalendarz Wykonawcy'),
            actions: [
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
                  provider.setSelectedDay(now);
                  provider.setFocusedDay(now);
                },
              ),
            ],
          ),
          body: provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    // Interaktywny kalendarz TableCalendar
                    Card(
                      margin: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                      elevation: 0.5,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: TableCalendar<Job>(
                        locale: 'pl_PL',
                        firstDay: DateTime.utc(2022, 1, 1),
                        lastDay: DateTime.utc(2035, 12, 31),
                        focusedDay: focusedDay,
                        calendarFormat: _calendarFormat,
                        availableCalendarFormats: const {
                          CalendarFormat.month: 'Miesiąc',
                          CalendarFormat.twoWeeks: '2 Tygodnie',
                          CalendarFormat.week: 'Tydzień',
                        },
                        startingDayOfWeek: StartingDayOfWeek.monday,
                        selectedDayPredicate: (day) {
                          return isSameDay(selectedDay, day);
                        },
                        onDaySelected: (newSelectedDay, newFocusedDay) {
                          provider.setSelectedDay(newSelectedDay);
                          provider.setFocusedDay(newFocusedDay);
                        },
                        onFormatChanged: (format) {
                          setState(() {
                            _calendarFormat = format;
                          });
                        },
                        onPageChanged: (newFocusedDay) {
                          provider.setFocusedDay(newFocusedDay);
                        },
                        eventLoader: (day) {
                          return provider.getJobsForDay(day);
                        },
                        calendarStyle: CalendarStyle(
                          todayDecoration: BoxDecoration(
                            color: theme.colorScheme.primary.withOpacity(0.35),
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
                          markerDecoration: BoxDecoration(
                            color: theme.colorScheme.secondary,
                            shape: BoxShape.circle,
                          ),
                          markersMaxCount: 4,
                          canMarkersOverflow: true,
                        ),
                        headerStyle: HeaderStyle(
                          formatButtonVisible: true,
                          titleCentered: true,
                          formatButtonShowsNext: false,
                          formatButtonDecoration: BoxDecoration(
                            border: Border.all(color: theme.colorScheme.primary),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          formatButtonTextStyle: TextStyle(
                            color: theme.colorScheme.primary,
                            fontSize: 12,
                          ),
                          titleTextStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),

                    // Pasek wybranego dnia
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16.0, vertical: 6.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            DateFormat('EEEE, d MMMM yyyy', 'pl_PL')
                                .format(selectedDay),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            'Liczba: ${jobsForSelectedDay.length}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Divider(height: 1),

                    // Lista zleceń na dany dzień
                    Expanded(
                      child: jobsForSelectedDay.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.event_available,
                                    size: 54,
                                    color: Colors.grey.shade300,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Brak zleceń w tym dniu',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Kliknij przycisk poniżej, aby dodać zlecenie.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.only(top: 4, bottom: 80),
                              itemCount: jobsForSelectedDay.length,
                              itemBuilder: (context, index) {
                                final job = jobsForSelectedDay[index];
                                return JobCard(job: job);
                              },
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
