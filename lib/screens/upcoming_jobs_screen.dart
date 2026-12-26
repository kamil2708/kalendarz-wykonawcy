import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/job_provider.dart';
import '../widgets/job_card.dart';
import 'job_form_screen.dart';

class UpcomingJobsScreen extends StatefulWidget {
  const UpcomingJobsScreen({super.key});

  @override
  State<UpcomingJobsScreen> createState() => _UpcomingJobsScreenState();
}

class _UpcomingJobsScreenState extends State<UpcomingJobsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showSearch = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Consumer<JobProvider>(
      builder: (context, provider, child) {
        final upcomingJobs = provider.getUpcomingJobs(
          limit: 100,
          applyFilters: true,
        );

        return Scaffold(
          appBar: AppBar(
            title: _showSearch
                ? TextField(
                    controller: _searchController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Szukaj zlecenia, klienta, adresu...',
                      border: InputBorder.none,
                    ),
                    onChanged: provider.setSearchQuery,
                  )
                : const Text('Nadchodzące zlecenia'),
            actions: [
              IconButton(
                icon: Icon(_showSearch ? Icons.close : Icons.search),
                tooltip: _showSearch ? 'Zamknij wyszukiwanie' : 'Szukaj',
                onPressed: () {
                  setState(() {
                    _showSearch = !_showSearch;
                    if (!_showSearch) {
                      _searchController.clear();
                      provider.setSearchQuery('');
                    }
                  });
                },
              ),
            ],
          ),
          body: Column(
            children: [
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  children: [
                    _UpcomingFilterChip(
                      label: 'Wszystkie',
                      selected: provider.statusFilter == JobStatusFilter.all,
                      onSelected: () =>
                          provider.setStatusFilter(JobStatusFilter.all),
                    ),
                    _UpcomingFilterChip(
                      label: 'Do zapłaty',
                      selected:
                          provider.statusFilter == JobStatusFilter.unpaid,
                      onSelected: () =>
                          provider.setStatusFilter(JobStatusFilter.unpaid),
                    ),
                    _UpcomingFilterChip(
                      label: 'Zapłacone',
                      selected: provider.statusFilter == JobStatusFilter.paid,
                      onSelected: () =>
                          provider.setStatusFilter(JobStatusFilter.paid),
                    ),
                    _UpcomingFilterChip(
                      label: 'Zaległe',
                      selected:
                          provider.statusFilter == JobStatusFilter.overdue,
                      onSelected: () =>
                          provider.setStatusFilter(JobStatusFilter.overdue),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: upcomingJobs.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.event_busy_outlined,
                                size: 64,
                                color: theme.colorScheme.outline,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Brak nadchodzących zleceń',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                provider.searchQuery.isNotEmpty ||
                                        provider.statusFilter !=
                                            JobStatusFilter.all
                                    ? 'Zmień lub wyczyść aktywne filtry.'
                                    : 'Dodaj nowe zlecenie, aby pojawiło się w harmonogramie.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              if (provider.searchQuery.isNotEmpty ||
                                  provider.statusFilter !=
                                      JobStatusFilter.all) ...[
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    provider.clearFilters();
                                  },
                                  child: const Text('Wyczyść filtry'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(top: 6, bottom: 88),
                        itemCount: upcomingJobs.length,
                        itemBuilder: (context, index) {
                          return JobCard(
                            job: upcomingJobs[index],
                            showDate: true,
                          );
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
                  builder: (context) => const JobFormScreen(),
                ),
              );
            },
            icon: const Icon(Icons.add),
            label: const Text('Nowe zlecenie'),
          ),
        );
      },
    );
  }
}

class _UpcomingFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  const _UpcomingFilterChip({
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
