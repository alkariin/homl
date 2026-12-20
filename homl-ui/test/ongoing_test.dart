import 'package:flutter_test/flutter_test.dart';

import 'package:homl/data/models/event.dart';
import 'package:homl/helpers/ongoing.dart';

Event event(int id, DateTime date,
        {DateTime? endDate, bool isOngoing = false}) =>
    Event(
        id: id,
        description: 'Event $id',
        date: date,
        endDate: endDate,
        isOngoing: isOngoing,
        tags: const []);

void main() {
  final today = DateTime(2026, 12, 20);

  test('only the open periods that have started', () {
    final events = [
      event(1, DateTime(2026, 12, 1), isOngoing: true),
      event(2, DateTime(2026, 11, 1), endDate: DateTime(2026, 11, 9)),
      event(3, DateTime(2026, 12, 19)),
      event(4, DateTime(2027, 1, 1), isOngoing: true),
      event(5, DateTime(2026, 12, 20), isOngoing: true),
    ];

    // The closed period, the single day and the period starting next year
    // are left out; one starting today is going on.
    expect([for (final e in ongoingEvents(events, today)) e.id], [5, 1]);
  });

  test('the most recently started first, the long ones last', () {
    final events = [
      event(1, DateTime(2019, 4, 1), isOngoing: true),
      event(2, DateTime(2026, 12, 15), isOngoing: true),
      event(3, DateTime(2026, 9, 5), isOngoing: true),
      event(4, DateTime(2026, 9, 5), isOngoing: true),
    ];

    // Same start: the newer event first, so the order never flickers.
    expect([for (final e in ongoingEvents(events, today)) e.id], [2, 4, 3, 1]);
  });

  test('none going on, an empty list', () {
    expect(ongoingEvents([event(1, DateTime(2026, 1, 1))], today), isEmpty);
  });
}
