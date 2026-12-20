import 'package:homl/data/models/event.dart';
import 'package:homl/helpers/event_period.dart';

/// The events going on as of [today], for the "Ongoing" panel of the Search
/// tab: the open periods that have started (one that starts later is not
/// going on yet), the most recently started first — the ones likeliest to
/// end soon, where a period of years would otherwise always lead.
List<Event> ongoingEvents(Iterable<Event> events, DateTime today) {
  final day = dayOf(today);
  return [
    for (final event in events)
      if (event.isOngoing && !dayOf(event.date).isAfter(day)) event,
  ]..sort((a, b) {
      final byStart = b.date.compareTo(a.date);
      return byStart != 0 ? byStart : b.id.compareTo(a.id);
    });
}
