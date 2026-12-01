import 'package:waylight_mobile/domain/models/information.dart';

/// The appointments of today and tomorrow, for the home tab (#350).
final class Agenda {
  /// Creates the agenda.
  const Agenda({this.today = const [], this.tomorrow = const []});

  /// Picks the events of the day of [now] and of the next day out of
  /// [events]. Events that are over by [now] are left out; one that spans
  /// both days is on both.
  factory Agenda.of(List<CalendarEvent> events, DateTime now) {
    final start = DateTime(now.year, now.month, now.day);
    final next = DateTime(now.year, now.month, now.day + 1);
    final after = DateTime(now.year, now.month, now.day + 2);
    List<CalendarEvent> on(DateTime from, DateTime to, {required bool open}) =>
        [
          for (final e in events)
            if (e.start.isBefore(to) &&
                e.end.isAfter(from) &&
                (!open || e.end.isAfter(now)))
              e,
        ]..sort(_byStart);
    return Agenda(
      today: on(start, next, open: true),
      tomorrow: on(next, after, open: false),
    );
  }

  /// What is still ahead today, all-day events first.
  final List<CalendarEvent> today;

  /// Tomorrow's events, all-day events first.
  final List<CalendarEvent> tomorrow;

  /// Whether there is nothing on either day.
  bool get isEmpty => today.isEmpty && tomorrow.isEmpty;

  static int _byStart(CalendarEvent a, CalendarEvent b) {
    if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
    return a.start.compareTo(b.start);
  }
}
