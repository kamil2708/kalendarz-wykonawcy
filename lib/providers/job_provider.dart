import 'package:flutter/foundation.dart';
import '../models/job_model.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';

class JobProvider extends ChangeNotifier {
  final DatabaseService _dbService = DatabaseService.instance;
  final NotificationService _notificationService = NotificationService.instance;

  List<Job> _jobs = [];
  DateTime _selectedDay = DateTime.now();
  DateTime _focusedDay = DateTime.now();
  bool _isLoading = false;

  List<Job> get jobs => _jobs;
  DateTime get selectedDay => _selectedDay;
  DateTime get focusedDay => _focusedDay;
  bool get isLoading => _isLoading;

  JobProvider() {
    loadJobs();
  }

  Future<void> loadJobs() async {
    _isLoading = true;
    notifyListeners();

    try {
      _jobs = await _dbService.getAllJobs();
    } catch (e) {
      debugPrint('Błąd wczytywania zleceń: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSelectedDay(DateTime day) {
    _selectedDay = day;
    notifyListeners();
  }

  void setFocusedDay(DateTime day) {
    _focusedDay = day;
    notifyListeners();
  }

  List<Job> getJobsForDay(DateTime day) {
    return _jobs.where((job) {
      return job.startDateTime.year == day.year &&
          job.startDateTime.month == day.month &&
          job.startDateTime.day == day.day;
    }).toList();
  }

  List<Job> getUpcomingJobs({int limit = 15}) {
    final now = DateTime.now();
    final upcoming = _jobs.where((job) {
      return job.startDateTime.isAfter(now) ||
          (job.startDateTime.year == now.year &&
              job.startDateTime.month == now.month &&
              job.startDateTime.day == now.day &&
              job.endDateTime.isAfter(now));
    }).toList();

    upcoming.sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
    if (upcoming.length > limit) {
      return upcoming.sublist(0, limit);
    }
    return upcoming;
  }

  Future<void> addJob(Job job) async {
    await _dbService.insertJob(job);
    _jobs.add(job);
    _jobs.sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
    
    // Zaplanowanie powiadomienia
    await _notificationService.scheduleJobNotification(job);
    
    notifyListeners();
  }

  Future<void> updateJob(Job job) async {
    await _dbService.updateJob(job);
    final index = _jobs.indexWhere((element) => element.id == job.id);
    if (index != -1) {
      _jobs[index] = job;
      _jobs.sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
      
      // Przeplanowanie powiadomienia
      await _notificationService.cancelJobNotification(job.id);
      await _notificationService.scheduleJobNotification(job);
      
      notifyListeners();
    }
  }

  Future<void> deleteJob(String jobId) async {
    await _dbService.deleteJob(jobId);
    _jobs.removeWhere((job) => job.id == jobId);
    
    // Anulowanie powiadomienia
    await _notificationService.cancelJobNotification(jobId);
    
    notifyListeners();
  }

  Future<void> togglePaymentStatus(Job job) async {
    final updatedJob = job.copyWith(isPaid: !job.isPaid);
    await updateJob(updatedJob);
  }
}
