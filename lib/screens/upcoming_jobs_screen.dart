import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/job_provider.dart';
import '../widgets/job_card.dart';
import 'job_form_screen.dart';

class UpcomingJobsScreen extends StatelessWidget {
  const UpcomingJobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<JobProvider>(
      builder: (context, provider, child) {
        final upcomingJobs = provider.getUpcomingJobs(limit: 50);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Nadchodzące zlecenia'),
          ),
          body: upcomingJobs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.event_busy_outlined,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Brak nadchodzących zleceń',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Dodaj nowe zlecenie, aby pojawiło się w harmonogramie.',
                        style: TextStyle(color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: upcomingJobs.length,
                  itemBuilder: (context, index) {
                    final job = upcomingJobs[index];
                    return JobCard(job: job);
                  },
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
