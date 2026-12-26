class JobSyncStatus {
  static const String local = 'local';
  static const String pending = 'pending';
  static const String synced = 'synced';
  static const String error = 'error';
}

class Job {
  final String id;
  final int notificationId;
  final String title;
  final String description;
  final DateTime startDateTime;
  final DateTime endDateTime;
  final String location;
  final String clientName;
  final String clientPhone;
  final String clientEmail;
  final double price;
  final bool isPaid;
  final DateTime? dueDate;
  final int reminderMinutesBefore; // 0 (brak), 15, 30, 60, 120, 1440 (1 dzień)
  final String? googleEventId;
  final String? googleCalendarId;
  final String syncStatus;
  final DateTime updatedAt;
  final bool isDeleted;

  Job({
    required this.id,
    int? notificationId,
    required this.title,
    required this.description,
    required this.startDateTime,
    required this.endDateTime,
    required this.location,
    required this.clientName,
    required this.clientPhone,
    required this.clientEmail,
    required this.price,
    required this.isPaid,
    this.dueDate,
    required this.reminderMinutesBefore,
    this.googleEventId,
    this.googleCalendarId,
    this.syncStatus = JobSyncStatus.local,
    DateTime? updatedAt,
    this.isDeleted = false,
  })  : notificationId = notificationId ?? generateNotificationId(id),
        updatedAt = updatedAt ?? DateTime.now();

  /// Deterministyczny 31-bitowy hash FNV-1a (stabilny między uruchomieniami i AOT).
  static int generateNotificationId(String seed) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < seed.length; i++) {
      hash ^= seed.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    final positive = hash & 0x7fffffff;
    return positive == 0 ? 1 : positive;
  }

  /// Czy zlecenie występuje w podanym dniu (obsługuje również zlecenia wielodniowe).
  bool occursOnDay(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    if (startDateTime.year == day.year &&
        startDateTime.month == day.month &&
        startDateTime.day == day.day) {
      return true;
    }
    return startDateTime.isBefore(dayEnd) && endDateTime.isAfter(dayStart);
  }

  bool get isMultiDay {
    return startDateTime.year != endDateTime.year ||
        startDateTime.month != endDateTime.month ||
        startDateTime.day != endDateTime.day;
  }

  bool get isOverdue {
    if (isPaid || dueDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    return dueDay.isBefore(today);
  }

  double get durationHours {
    final minutes = endDateTime.difference(startDateTime).inMinutes;
    return minutes > 0 ? minutes / 60.0 : 0.0;
  }

  double? get hourlyRate {
    final hours = durationHours;
    if (price <= 0 || hours <= 0) return null;
    return price / hours;
  }

  Job copyWith({
    String? id,
    int? notificationId,
    String? title,
    String? description,
    DateTime? startDateTime,
    DateTime? endDateTime,
    String? location,
    String? clientName,
    String? clientPhone,
    String? clientEmail,
    double? price,
    bool? isPaid,
    DateTime? dueDate,
    bool clearDueDate = false,
    int? reminderMinutesBefore,
    String? googleEventId,
    bool clearGoogleEventId = false,
    String? googleCalendarId,
    bool clearGoogleCalendarId = false,
    String? syncStatus,
    DateTime? updatedAt,
    bool? isDeleted,
  }) {
    final nextId = id ?? this.id;
    return Job(
      id: nextId,
      notificationId: notificationId ?? this.notificationId,
      title: title ?? this.title,
      description: description ?? this.description,
      startDateTime: startDateTime ?? this.startDateTime,
      endDateTime: endDateTime ?? this.endDateTime,
      location: location ?? this.location,
      clientName: clientName ?? this.clientName,
      clientPhone: clientPhone ?? this.clientPhone,
      clientEmail: clientEmail ?? this.clientEmail,
      price: price ?? this.price,
      isPaid: isPaid ?? this.isPaid,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      googleEventId:
          clearGoogleEventId ? null : (googleEventId ?? this.googleEventId),
      googleCalendarId: clearGoogleCalendarId
          ? null
          : (googleCalendarId ?? this.googleCalendarId),
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'notificationId': notificationId,
      'title': title,
      'description': description,
      'startDateTime': startDateTime.toIso8601String(),
      'endDateTime': endDateTime.toIso8601String(),
      'location': location,
      'clientName': clientName,
      'clientPhone': clientPhone,
      'clientEmail': clientEmail,
      'price': price,
      'isPaid': isPaid ? 1 : 0,
      'dueDate': dueDate?.toIso8601String(),
      'reminderMinutesBefore': reminderMinutesBefore,
      'googleEventId': googleEventId,
      'googleCalendarId': googleCalendarId,
      'syncStatus': syncStatus,
      'updatedAt': updatedAt.toIso8601String(),
      'isDeleted': isDeleted ? 1 : 0,
    };
  }

  factory Job.fromMap(Map<String, dynamic> map) {
    final id = map['id'] as String;
    final rawDueDate = map['dueDate'] as String?;
    final rawUpdatedAt = map['updatedAt'] as String?;
    return Job(
      id: id,
      notificationId:
          (map['notificationId'] as int?) ?? generateNotificationId(id),
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      startDateTime: DateTime.parse(map['startDateTime'] as String),
      endDateTime: DateTime.parse(map['endDateTime'] as String),
      location: map['location'] as String? ?? '',
      clientName: map['clientName'] as String? ?? '',
      clientPhone: map['clientPhone'] as String? ?? '',
      clientEmail: map['clientEmail'] as String? ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
      isPaid: (map['isPaid'] as int? ?? 0) == 1,
      dueDate:
          (rawDueDate != null && rawDueDate.isNotEmpty)
              ? DateTime.tryParse(rawDueDate)
              : null,
      reminderMinutesBefore: (map['reminderMinutesBefore'] as int?) ?? 0,
      googleEventId: map['googleEventId'] as String?,
      googleCalendarId: map['googleCalendarId'] as String?,
      syncStatus: map['syncStatus'] as String? ?? JobSyncStatus.local,
      updatedAt:
          (rawUpdatedAt != null && rawUpdatedAt.isNotEmpty)
              ? (DateTime.tryParse(rawUpdatedAt) ?? DateTime.now())
              : DateTime.now(),
      isDeleted: (map['isDeleted'] as int? ?? 0) == 1,
    );
  }
}
