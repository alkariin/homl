import 'package:flutter_test/flutter_test.dart';

import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/timeline.dart';

void main() {
  final today = DateTime(2026, 10, 17, 21, 30);

  final may = Tag(id: 1, tag: 'May', idCategory: 1);
  final alice = Tag(id: 10, tag: 'Alice', idCategory: 2);
  final ali = Tag(id: 11, tag: 'Ali', idCategory: 2, idParentTag: 10);
  final bob = Tag(id: 12, tag: 'Bob', idCategory: 2);
  final rome = Tag(id: 20, tag: 'Rome', idCategory: 3);

  Category category(int id, String name, CategoryKind kind, List<Tag> tags) =>
      Category(
          id: id,
          category: name,
          color: '#60ccff',
          isLocked: false,
          kind: kind,
          tags: tags);
  final categories = [
    category(1, 'Dates', CategoryKind.date, [may]),
    category(2, 'Persons', CategoryKind.person, [bob, alice, ali]),
    category(3, 'Trips', CategoryKind.custom, [rome]),
    category(4, 'Empty', CategoryKind.custom, []),
  ];

  var id = 0;
  Event event(DateTime date, List<Tag> tags,
          {DateTime? end, bool isOngoing = false}) =>
      Event(
          id: ++id,
          description: '',
          date: date,
          endDate: end,
          isOngoing: isOngoing,
          tags: tags);

  Timeline over(List<Event> events, {DayRange? range}) =>
      timelineOf(events, categories, today: today, range: range);

  /// The row of the category or of the tag called [name].
  TimelineRow rowOf(Timeline timeline, String name) {
    for (final entry in timeline.categories) {
      if (entry.category?.category == name) return entry.row;
      for (final (tag, row) in entry.tags) {
        if (tag.tag == name) return row;
      }
    }
    throw StateError('No row for $name');
  }

  int month(int year, int month) => monthIndexOf(DateTime(year, month));

  group('timelineOf', () {
    test('files each event under its categories and main tags', () {
      final timeline = over([
        event(DateTime(2024, 5, 1), [may, ali, bob]),
        event(DateTime(2024, 5, 9), [alice, ali, rome]),
        event(DateTime(2025, 1, 1), [alice]),
      ]);

      expect(timeline.categories.map((entry) => entry.category!.category),
          ['Persons', 'Trips']);
      // Once per event, however many of its tags it carries.
      expect(rowOf(timeline, 'Persons').events, 3);
      expect(rowOf(timeline, 'Persons').months,
          {month(2024, 5): 2, month(2025, 1): 1});
      // A synonym counts for its main tag, the most used comes first.
      expect(timeline.categories.first.tags.map((tagged) => tagged.$1.tag),
          ['Alice', 'Bob']);
      expect(rowOf(timeline, 'Alice').events, 3);
      expect(rowOf(timeline, 'Rome').months, {month(2024, 5): 1});
    });

    test('the events without a tag come last, on a row of their own', () {
      final timeline = over([
        event(DateTime(2024, 5, 1), [may]),
        event(DateTime(2024, 6, 1), [rome]),
      ]);

      expect(timeline.categories.last.category, isNull);
      expect(timeline.categories.last.row.months, {month(2024, 5): 1});
      expect(timeline.categories, hasLength(2));
    });

    test('a period is a band from a month on, a mark under it', () {
      final row = rowOf(
          over([
            event(DateTime(2024, 5, 30), [rome], end: DateTime(2024, 6, 2)),
            event(DateTime(2024, 7, 1), [rome], end: DateTime(2024, 7, 31)),
          ]),
          'Rome');

      expect(row.months, {month(2024, 5): 1});
      expect(row.spans.single.start, DateTime.utc(2024, 7, 1));
      expect(row.spans.single.end, DateTime.utc(2024, 7, 31));
      expect(row.events, 2);
    });

    test('an open period runs until today, or is its first day so far', () {
      final spans = rowOf(
              over([
                event(DateTime(2026, 10, 10), [rome], isOngoing: true),
                event(DateTime(2027, 1, 10), [rome], isOngoing: true),
              ]),
              'Rome')
          .spans;

      expect(spans.first.isOngoing, isTrue);
      expect(spans.first.end, DateTime.utc(2026, 10, 17));
      expect(spans.last.end, spans.last.start);
    });

    test('a range cuts what goes beyond it', () {
      final timeline = over([
        event(DateTime(2019, 5, 1), [rome], isOngoing: true),
        event(DateTime(2023, 12, 30), [bob], end: DateTime(2024, 1, 2)),
      ], range: DayRange(DateTime(2024), DateTime(2024, 12, 31)));

      expect(timeline.axisStart, DateTime.utc(2024));
      expect(timeline.axisEnd, DateTime.utc(2025));
      final span = rowOf(timeline, 'Rome').spans.single;
      expect((span.start, span.end),
          (DateTime.utc(2024), DateTime.utc(2024, 12, 31)));
      // It goes on after the range: no end to fade out here.
      expect(span.isOngoing, isFalse);
      expect(rowOf(timeline, 'Bob').months, {month(2024, 1): 1});
    });

    test('the axis spans whole years, the current one without events', () {
      final timeline = over([
        event(DateTime(2014, 9, 1), [rome]),
        event(DateTime(2022, 10, 1), [rome], isOngoing: true),
      ]);
      expect(timeline.axisStart, DateTime.utc(2014));
      expect(timeline.axisEnd, DateTime.utc(2027));

      final empty = over([]);
      expect(empty.categories, isEmpty);
      expect(empty.axisStart, DateTime.utc(2026));
      expect(empty.axisEnd, DateTime.utc(2027));
    });
  });

  group('the axis', () {
    final timeline = over([
      event(DateTime(2020, 1, 1), [rome], end: DateTime(2021, 12, 31)),
    ]);

    test('goes from 0 at its start to 1 at its end', () {
      expect(timeline.positionOf(DateTime(2020, 1, 1)), 0);
      expect(timeline.positionOf(DateTime(2022, 1, 1)), 1);
      expect(timeline.positionOf(DateTime(2021, 1, 1)), closeTo(0.5, 0.01));
    });

    test('a tap picks a year, or a month of a single year', () {
      expect(timeline.rangeAt(0.2),
          DayRange(DateTime(2020), DateTime(2020, 12, 31)));
      expect(timeline.rangeAt(1),
          DayRange(DateTime(2021), DateTime(2021, 12, 31)));

      final oneYear = over([
        event(DateTime(2024, 5, 1), [rome])
      ]);
      expect(oneYear.rangeAt(0.12),
          DayRange(DateTime(2024, 2), DateTime(2024, 2, 29)));
      expect(oneYear.rangeAt(-0.1),
          DayRange(DateTime(2024, 1), DateTime(2024, 1, 31)));
    });

    test('a row knows what it has in a range', () {
      final row = rowOf(
          over([
            event(DateTime(2020, 3, 1), [rome], end: DateTime(2021, 6, 30)),
            event(DateTime(2024, 5, 1), [rome]),
          ]),
          'Rome');
      DayRange year(int year) =>
          DayRange(DateTime(year), DateTime(year, 12, 31));

      expect([for (var y = 2019; y <= 2025; y++) row.touches(year(y))],
          [false, true, true, false, false, true, false]);
    });

    test('is labelled every year, or by the smallest round step that fits', () {
      List<int> ticks(int first, int last, int max) => over([
            event(DateTime(first), [rome], end: DateTime(last, 12, 31))
          ]).tickYears(max);

      expect(ticks(2020, 2024, 6), [2020, 2021, 2022, 2023, 2024]);
      expect(ticks(2009, 2026, 6), [2010, 2015, 2020, 2025]);
      expect(ticks(2011, 2026, 10),
          [2012, 2014, 2016, 2018, 2020, 2022, 2024, 2026]);
      expect(ticks(1950, 2026, 6), [1960, 1980, 2000, 2020]);
    });
  });
}
