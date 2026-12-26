import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/helpers/categories.dart';
import 'package:homl/helpers/event_period.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/tag_usage.dart';

/// A period long enough to be drawn as a band.
class TimelineSpan {
  final DateTime start;

  /// Last day it covers: the end of a closed period, today for an open one
  /// (its start, while that is still to come).
  final DateTime end;

  /// It has not ended by [end].
  final bool isOngoing;

  const TimelineSpan(this.start, this.end, {this.isOngoing = false});
}

/// The events of a category, or of one of its tags, over time.
class TimelineRow {
  /// How many events carry it.
  int get events => _events;
  int _events = 0;

  /// The single days, and the periods under a month, which would be thinner
  /// than one: how many started in each month (see [monthIndexOf]).
  final Map<int, int> months = {};

  /// The longer periods, and the open ones.
  final List<TimelineSpan> spans = [];

  void _add(TimelineSpan span, {required bool isShort}) {
    _events++;
    if (isShort) {
      final month = monthIndexOf(span.start);
      months[month] = (months[month] ?? 0) + 1;
    } else {
      spans.add(span);
    }
  }

  /// Something is drawn in [range].
  bool touches(DayRange range) =>
      months.keys.any((month) =>
          month >= monthIndexOf(range.first) &&
          month <= monthIndexOf(range.last)) ||
      spans.any((span) =>
          !span.start.isAfter(range.last) && !span.end.isBefore(range.first));
}

/// A month as a number, one apart from the next one's.
int monthIndexOf(DateTime day) => day.year * 12 + day.month - 1;

/// A category of the timeline with its main tags, the most used first. The
/// events without any tag are in one without a [category].
class TimelineCategory {
  final Category? category;
  final TimelineRow row;
  final List<(Tag, TimelineRow)> tags;

  const TimelineCategory(this.category, this.row, this.tags);
}

/// Some events by category and tag, on a shared axis of whole years.
class Timeline {
  /// In the order of the app, those without an event left out.
  final List<TimelineCategory> categories;

  /// The axis: from 1 January of the earliest day to 1 January after the
  /// latest one, so every year it shows is whole.
  final DateTime axisStart;
  final DateTime axisEnd;

  const Timeline(
      {required this.categories,
      required this.axisStart,
      required this.axisEnd});

  int get years => axisEnd.year - axisStart.year;

  /// Where [day] falls on the axis, from 0 (its start) to 1 (its end).
  double positionOf(DateTime day) {
    final total = axisEnd.difference(axisStart).inDays;
    return dayOf(day).difference(axisStart).inDays / total;
  }

  /// What a tap at [position] on the axis picks: the year there or, on an
  /// axis of one year, the month. A finger could not aim at a month any
  /// thinner.
  DayRange rangeAt(double position) {
    final total = axisEnd.difference(axisStart).inDays;
    final day = axisStart
        .add(Duration(days: (position * total).floor().clamp(0, total - 1)));
    return years == 1
        ? DayRange(DateTime.utc(day.year, day.month),
            DateTime.utc(day.year, day.month + 1, 0))
        : DayRange(DateTime.utc(day.year), DateTime.utc(day.year, 12, 31));
  }

  /// The years to label on the axis: every one when they fit, otherwise
  /// every 2, 5, 10… — the smallest step giving at most [maxTicks], on
  /// round years.
  List<int> tickYears(int maxTicks) {
    final firstYear = axisStart.year;
    final lastYear = axisEnd.year;
    const steps = [1, 2, 5, 10, 20, 25, 50, 100];
    final step = steps.firstWhere((step) => years / step <= maxTicks,
        orElse: () => steps.last);
    final firstTick = (firstYear + step - 1) ~/ step * step;
    return [for (var year = firstTick; year < lastYear; year += step) year];
  }
}

/// The timeline of [events] as of [today]: each one in the row of every main
/// tag it carries (a synonym's in its main tag's), once in the row of each of
/// their categories. Dates is left out: the axis says it. [range] cuts what
/// goes beyond it, so a search on a year is drawn over that year alone.
Timeline timelineOf(List<Event> events, List<Category> categories,
    {required DateTime today, DayRange? range}) {
  final now = dayOf(today);
  final dateIds = dateCategoryIds(categories);
  final shown = [
    for (final category in categories)
      if (!dateIds.contains(category.id)) category
  ];
  // The categories say where a tag is filed: a cached event may have been
  // saved before it moved.
  final filed = {
    for (final category in shown)
      for (final tag in category.tags)
        tag.id: (category.id, tag.idParentTag ?? tag.id)
  };

  final byCategory = <int, TimelineRow>{};
  final byTag = <int, TimelineRow>{};
  final untagged = TimelineRow();
  int? firstYear, lastYear;

  for (final event in events) {
    var start = dayOf(event.date);
    var end = event.isOngoing ? now : dayOf(event.endDate ?? event.date);
    if (end.isBefore(start)) end = start;
    final isShort =
        !event.isOngoing && end.difference(start).inDays + 1 < monthsFromDays;
    var isOngoing = event.isOngoing;
    if (range != null) {
      if (start.isBefore(range.first)) start = range.first;
      if (end.isAfter(range.last)) {
        end = range.last;
        isOngoing = false;
      }
    }
    final span = TimelineSpan(start, end, isOngoing: isOngoing);

    final places = [
      for (final tag in event.tags)
        if (filed[tag.id] case final place?) place
    ];
    for (final id in {for (final (category, _) in places) category}) {
      (byCategory[id] ??= TimelineRow())._add(span, isShort: isShort);
    }
    for (final id in {for (final (_, tag) in places) tag}) {
      (byTag[id] ??= TimelineRow())._add(span, isShort: isShort);
    }
    if (places.isEmpty) untagged._add(span, isShort: isShort);

    if (firstYear == null || start.year < firstYear) firstYear = start.year;
    if (lastYear == null || end.year > lastYear) lastYear = end.year;
  }

  final counts = {
    for (final MapEntry(:key, :value) in byTag.entries) key: value.events
  };
  return Timeline(
    categories: [
      for (final category in shown)
        if (byCategory[category.id] case final row?)
          TimelineCategory(category, row, [
            for (final tag in sortedTags([
              for (final tag in category.tags)
                if (byTag.containsKey(tag.id)) tag
            ], TagSort.usage, counts: counts, locale: 'en'))
              (tag, byTag[tag.id]!)
          ]),
      if (untagged.events > 0) TimelineCategory(null, untagged, const []),
    ],
    axisStart: DateTime.utc(firstYear ?? now.year),
    axisEnd: DateTime.utc((lastYear ?? now.year) + 1),
  );
}
