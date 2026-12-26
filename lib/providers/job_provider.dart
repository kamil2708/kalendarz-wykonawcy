import 'package:flutter/foundation.dart';
import '../models/job_model.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';

enum JobStatusFilter { all, unpaid, paid, overdue }

class MonthlySummary {
  final double total;
  final double paid;
  final double unpaid;
  final double overdue;
  final int count;
  final double totalHours;

  const MonthlySummary({
    required this.total,
    required this.paid,
    required this.unpaid,
    required this.overdue,
    required this.count,
    required this.totalHours,
  });
}

class JobProvider extends ChangeNotifier {
  final DatabaseService _dbService = DatabaseService.instance;
  final NotificationService _notificationService = NotificationService.instance;

  List<Job> _jobs = [];
  Map<DateTime, List<Job>> _jobsByDay = {};
  DateTime _selectedDay = _normalizeDay(DateTime.now());
  DateTime _focusedDay = _normalizeDay(DateTime.now());
  bool _isLoading = false;
  String? _errorMessage;

  String _searchQuery = '';
  JobStatusFilter _statusFilter = JobStatusFilter.all;

  List<Job> get jobs => _jobs;
  DateTime get selectedDay => _selectedDay;
  DateTime get focusedDay => _focusedDay;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  JobStatusFilter get statusFilter => _statusFilter;

  JobProvider() {
    loadJobs();
  }

  static DateTime _normalizeDay(DateTime day) {
    return DateTime(day.year, day.month, day.day);
  }

  Future<void> loadJobs({bool rescheduleNotifications = true}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _jobs = await _dbService.getAllActiveJobs();
      _rebuildDayIndex();
      if (rescheduleNotifications) {
        await _notificationService.rescheduleAllNotifications(_jobs);
      }
    } catch (e) {
      debugPrint('Błąd wczytywania zleceń: $e');
      _errorMessage = 'Nie udało się wczytać zleceń z bazy danych: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _rebuildDayIndex() {
    final map = <DateTime, List<Job>>{};
    for (final job in _jobs) {
      final startDay = _normalizeDay(job.startDateTime);
      final endDay = _normalizeDay(job.endDateTime);

      DateTime current = startDay;
      int safetyDays = 0;
      while (!current.isAfter(endDay) && safetyDays < 366) {
        if (job.occursOnDay(current)) {
          map.putIfAbsent(current, () => []).add(job);
        }
        current = DateTime(current.year, current.month, current.day + 1);
        safetyDays++;
      }
    }
    _jobsByDay = map;
  }

  void setSelectedDay(DateTime day) {
    _selectedDay = _normalizeDay(day);
    notifyListeners();
  }

  void setFocusedDay(DateTime day) {
    _focusedDay = _normalizeDay(day);
    notifyListeners();
  }

  void setSearchQuery(String query) {
    final normalized = query.trim();
    if (_searchQuery == normalized) return;
    _searchQuery = normalized;
    notifyListeners();
  }

  void setStatusFilter(JobStatusFilter filter) {
    if (_statusFilter == filter) return;
    _statusFilter = filter;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _statusFilter = JobStatusFilter.all;
    notifyListeners();
  }

  bool _matchesFilters(Job job) {
    switch (_statusFilter) {
      case JobStatusFilter.all:
        break;
      case JobStatusFilter.paid:
        if (!job.isPaid) return false;
        break;
      case JobStatusFilter.unpaid:
        if (job.isPaid) return false;
        break;
      case JobStatusFilter.overdue:
        if (!job.isOverdue) return false;
        break;
    }

    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      final matches = job.title.toLowerCase().contains(q) ||
          job.description.toLowerCase().contains(q) ||
          job.location.toLowerCase().contains(q) ||
          job.clientName.toLowerCase().contains(q) ||
          job.clientPhone.toLowerCase().contains(q) ||
          job.clientEmail.toLowerCase().contains(q);
      if (!matches) return false;
    }
    return true;
  }

  List<Job> getJobsForDay(DateTime day) {
    return _jobsByDay[_normalizeDay(day)] ?? const [];
  }

  List<Job> getFilteredJobsForDay(DateTime day) {
    return getJobsForDay(day).where(_matchesFilters).toList();
  }

  List<Job> getUpcomingJobs({int limit = 50, bool applyFilters = false}) {
    final now = DateTime.now();
    final upcoming = _jobs.where((job) {
      if (!job.endDateTime.isAfter(now)) return false;
      if (applyFilters && !_matchesFilters(job)) return false;
      return true;
    }).toList();

    upcoming.sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
    if (upcoming.length > limit) {
      return upcoming.sublist(0, limit);
    }
    return upcoming;
  }

  MonthlySummary getMonthlySummary(DateTime month) {
    double total = 0;
    double paid = 0;
    double unpaid = 0;
    double overdue = 0;
    double totalHours = 0;
    int count = 0;

    for (final job in _jobs) {
      if (job.startDateTime.year == month.year &&
          job.startDateTime.month == month.month) {
        count++;
        total += job.price;
        totalHours += job.durationHours;
        if (job.isPaid) {
          paid += job.price;
        } else {
          unpaid += job.price;
          if (job.isOverdue) {
            overdue += job.price;
          }
        }
      }
    }

    return MonthlySummary(
      total: total,
      paid: paid,
      unpaid: unpaid,
      overdue: overdue,
      count: count,
      totalHours: totalHours,
    );
  }

  Job? findById(String id) {
    for (final job in _jobs) {
      if (job.id == id) return job;
    }
    return null;
  }

  Future<Job> addJob(Job job) async {
    final prepared = job.copyWith(
      syncStatus: JobSyncStatus.pending,
      updatedAt: DateTime.now(),
      isDeleted: false,
    );
    await _dbService.insertJob(prepared);
    _jobs.add(prepared);
    _jobs.sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
    _rebuildDayIndex();

    await _notificationService.scheduleJobNotification(prepared);
    notifyListeners();
    return prepared;
  }

  Future<Job> updateJob(Job job) async {
    final prepared = job.copyWith(
      syncStatus: JobSyncStatus.pending,
      updatedAt: DateTime.now(),
    );
    await _dbService.updateJob(prepared);

    final index = _jobs.indexWhere((element) => element.id == prepared.id);
    if (index != -1) {
      _jobs[index] = prepared;
    } else {
      _jobs.add(prepared);
    }
    _jobs.sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
    _rebuildDayIndex();

    await _notificationService.cancelJobNotification(prepared.notificationId);
    await _notificationService.scheduleJobNotification(prepared);
    notifyListeners();
    return prepared;
  }

  Future<void> deleteJob(Job job) async {
    if (job.googleEventId != null && job.googleEventId!.isNotEmpty) {
      await _dbService.softDeleteJob(job.id);
    } else {
      await _dbService.hardDeleteJob(job.id);
    }

    _jobs.removeWhere((item) => item.id == job.id);
    _rebuildDayIndex();

    await _notificationService.cancelJobNotification(job.notificationId);
    notifyListeners();
  }

  Future<Job> togglePaymentStatus(Job job) async {
    final updatedJob = job.copyWith(
      isPaid: !job.isPaid,
      clearDueDate: !job.isPaid,
    );
    return updateJob(updatedJob);
  }

  Future<void> applySyncResult({
    required String jobId,
    required String syncStatus,
    String? googleEventId,
    String? googleCalendarId,
  }) async {
    final existing = findById(jobId);
    if (existing == null) return;

    final updated = existing.copyWith(
      syncStatus: syncStatus,
      googleEventId: googleEventId ?? existing.googleEventId,
      googleCalendarId: googleCalendarId ?? existing.googleCalendarId,
    );
    await _dbService.updateJob(updated);

    final idx = _jobs.indexWhere((j) => j.id == jobId);
    if (idx != -1) {
      _jobs[idx] = updated;
      _rebuildDayIndex();
      notifyListeners();
    }
  }

  Future<String> exportBackupJson() => _dbService.exportJobsToJson();

  Future<int> importBackupJson(String rawJson) async {
    final count = await _dbService.importJobsFromJson(rawJson);
    await loadJobs(rescheduleNotifications: true);
    return count;
  }
}
