class GoogleCalendarEventItem {
  final String id;
  final String calendarId;
  final String summary;
  final String description;
  final String location;
  final DateTime startDateTime;
  final DateTime endDateTime;
  final bool isAllDay;
  final String? htmlLink;

  const GoogleCalendarEventItem({
    required this.id,
    required this.calendarId,
    required this.summary,
    required this.description,
    required this.location,
    required this.startDateTime,
    required this.endDateTime,
    required this.isAllDay,
    this.htmlLink,
  });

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
}

class GoogleCalendarSummary {
  final String id;
  final String name;
  final bool isPrimary;

  const GoogleCalendarSummary({
    required this.id,
    required this.name,
    required this.isPrimary,
  });
}
