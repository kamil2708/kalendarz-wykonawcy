class Job {
  final String id;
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
  final int reminderMinutesBefore; // np. 0 (brak), 15, 60, 1440 (1 dzień)

  const Job({
    required this.id,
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
    required this.reminderMinutesBefore,
  });

  Job copyWith({
    String? id,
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
    int? reminderMinutesBefore,
  }) {
    return Job(
      id: id ?? this.id,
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
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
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
      'reminderMinutesBefore': reminderMinutesBefore,
    };
  }

  factory Job.fromMap(Map<String, dynamic> map) {
    return Job(
      id: map['id'] as String,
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
      reminderMinutesBefore: (map['reminderMinutesBefore'] as int?) ?? 0,
    );
  }

  // Wytwarza unikalny integer ID bazujący na hashcode dla notyfikacji systemowych
  int get notificationId => id.hashCode.abs() % 2147483647;
}
