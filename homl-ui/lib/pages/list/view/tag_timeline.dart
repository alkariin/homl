import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/helpers/activity.dart';
import 'package:homl/helpers/category_labels.dart';
import 'package:homl/helpers/colors.dart' as palette;
import 'package:homl/helpers/date_tags.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/helpers/timeline.dart';
import 'package:homl/l10n/app_localizations.dart';

/// The Search tab's other view: when each category, and each of its tags, was
/// there. A row per category, unfolding into a row per tag, on a shared axis
/// of years that fits the screen width: a mark per month with events, the
/// darker the more, and a band per long period.
///
/// Slivers, so it scrolls in the page's CustomScrollView with the pull to
/// refresh; the axis stays pinned on top.
class TagTimeline extends StatelessWidget {
  /// Inset of the rows, aligned on the list.
  static const double sidePadding = 20;

  /// Room a label needs on the axis.
  static const double _tickSpacing = 36;

  final Timeline timeline;

  /// The render time: where the today line falls.
  final DateTime today;

  /// The categories unfolded, by id.
  final Set<int> expanded;

  /// A tap on a category's name.
  final void Function(Category category) onToggle;

  /// A tap on a tag's name, or on something drawn: shows the events of [tag]
  /// (of the whole [category] when null), in [range] when one was aimed at.
  final void Function(Category category, Tag? tag, DayRange? range) onShow;

  const TagTimeline(
      {required this.timeline,
      required this.today,
      required this.expanded,
      required this.onToggle,
      required this.onShow,
      super.key});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();

    // The page spans the screen: the names take a third of it, the axis has
    // the rest.
    final width = MediaQuery.sizeOf(context).width - 2 * sidePadding;
    final labelWidth = (width * 0.32).clamp(96.0, 220.0);
    final axisWidth = width - labelWidth;
    final maxTicks = math.max(1, (axisWidth / _tickSpacing).floor());
    final ticks = timeline.years == 1
        // One year: every third month.
        ? [
            for (var month = 1; month <= 12; month += 3)
              (
                DateFormat.MMM(locale)
                    .format(DateTime(timeline.axisStart.year, month)),
                timeline
                    .positionOf(DateTime.utc(timeline.axisStart.year, month))
              )
          ]
        : [
            for (final year in timeline.tickYears(maxTicks))
              ('$year', timeline.positionOf(DateTime.utc(year)))
          ];
    final todayPosition = timeline.positionOf(today);
    final todayLine =
        todayPosition >= 0 && todayPosition <= 1 ? todayPosition : null;

    _Row row(TimelineCategory entry, [(Tag, TimelineRow)? tagged]) {
      final category = entry.category;
      final tag = tagged?.$1;
      final events = tagged?.$2 ?? entry.row;
      return _Row(
        name: tag != null
            ? localizedTagName(tag.tag, locale)
            : category == null
                ? localization.timeline_untagged
                : localizedCategoryName(category, localization),
        isTag: tag != null,
        isExpanded: category == null || tag != null
            ? null
            : expanded.contains(category.id),
        labelWidth: labelWidth,
        timeline: timeline,
        row: events,
        // The Others grey is too pale for a mark: a darker one instead.
        color: category == null || category.kind == CategoryKind.other
            ? Color.alphaBlend(context.homl.ink.withValues(alpha: 0.5),
                context.homl.background)
            : palette.darken(palette.colorFromHex(category.color), .1),
        gridLines: [for (final (_, position) in ticks) position],
        todayPosition: todayLine,
        onLabelTap: category == null
            ? null
            : tag == null
                ? () => onToggle(category)
                : () => onShow(category, tag, null),
        onPick:
            category == null ? null : (range) => onShow(category, tag, range),
      );
    }

    final rows = [
      for (final entry in timeline.categories) ...[
        row(entry),
        if (expanded.contains(entry.category?.id))
          for (final tagged in entry.tags) row(entry, tagged),
      ],
    ];

    return SliverMainAxisGroup(slivers: [
      SliverPersistentHeader(
        pinned: true,
        delegate: _AxisHeader(
            left: labelWidth, ticks: ticks, todayPosition: todayLine),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(sidePadding, 4, sidePadding, 25),
        sliver: SliverList.builder(
            itemCount: rows.length, itemBuilder: (_, index) => rows[index]),
      ),
    ]);
  }
}

/// The pinned axis: a tick and its label at the start of each labelled year
/// (or month), and a gold dot where today falls.
class _AxisHeader extends SliverPersistentHeaderDelegate {
  static const double _height = 30;

  /// Where the axis starts, after the names.
  final double left;
  final List<(String, double)> ticks;
  final double? todayPosition;

  const _AxisHeader(
      {required this.left, required this.ticks, required this.todayPosition});

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    final mutedInk = context.homl.ink.withValues(alpha: 0.55);

    return Container(
      // Opaque enough to read over the rows scrolling under it.
      color: context.homl.background.withValues(alpha: 0.94),
      padding: EdgeInsets.only(
          left: TagTimeline.sidePadding + left, right: TagTimeline.sidePadding),
      child: LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
                height: 1, color: context.homl.ink.withValues(alpha: 0.12)),
          ),
          for (final (label, position) in ticks) ...[
            Positioned(
              left: position * width,
              bottom: 0,
              child: Container(
                  width: 1,
                  height: 6,
                  color: context.homl.ink.withValues(alpha: 0.3)),
            ),
            Positioned(
              // A label at the far right is pulled back inside the axis.
              left: math.min(position * width + 3, width - 30),
              bottom: 5,
              child: Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: mutedInk)),
            ),
          ],
          if (todayPosition != null)
            Positioned(
              left: todayPosition! * width - 3,
              bottom: -3,
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                    color: palette.yellow, shape: BoxShape.circle),
              ),
            ),
        ]);
      }),
    );
  }

  @override
  bool shouldRebuild(_AxisHeader oldDelegate) => true;
}

/// A category, or one of its tags under it: its name, then its events on the
/// axis.
class _Row extends StatelessWidget {
  final String name;
  final bool isTag;

  /// Whether the category is unfolded; null when there is nothing to unfold.
  final bool? isExpanded;
  final double labelWidth;
  final Timeline timeline;
  final TimelineRow row;
  final Color color;
  final List<double> gridLines;
  final double? todayPosition;
  final VoidCallback? onLabelTap;
  final void Function(DayRange range)? onPick;

  const _Row(
      {required this.name,
      required this.isTag,
      required this.isExpanded,
      required this.labelWidth,
      required this.timeline,
      required this.row,
      required this.color,
      required this.gridLines,
      required this.todayPosition,
      required this.onLabelTap,
      required this.onPick});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final ink = context.homl.ink;
    final fontSize = isTag ? 13.0 : 14.0;
    final height = math.max(isTag ? 36.0 : 44.0,
        MediaQuery.textScalerOf(context).scale(fontSize) * 1.3 + 12);
    final axisWidth = MediaQuery.sizeOf(context).width -
        2 * TagTimeline.sidePadding -
        labelWidth;

    return SizedBox(
      height: height,
      child: Row(children: [
        SizedBox(
          width: labelWidth,
          height: height,
          child: Semantics(
            button: onLabelTap != null,
            expanded: isExpanded,
            child: InkWell(
              onTap: onLabelTap,
              borderRadius: BorderRadius.circular(8),
              child: Row(children: [
                // The names line up, with or without a chevron.
                SizedBox(
                  width: 18,
                  child: isExpanded == null
                      ? null
                      : AnimatedRotation(
                          turns: isExpanded! ? 0 : -0.25,
                          duration: const Duration(milliseconds: 200),
                          child: Icon(Icons.expand_more,
                              size: 18, color: ink.withValues(alpha: 0.5)),
                        ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Text(
                    name,
                    semanticsLabel:
                        '$name, ${localization.list_eventCount(row.events)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: isTag ? FontWeight.w400 : FontWeight.w600,
                        color: onLabelTap == null
                            ? ink.withValues(alpha: 0.55)
                            : ink),
                  ),
                ),
                const SizedBox(width: 8),
              ]),
            ),
          ),
        ),
        // Where nothing is drawn, a tap does what the name does.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: onPick == null
              ? null
              : (details) {
                  final range =
                      timeline.rangeAt(details.localPosition.dx / axisWidth);
                  if (row.touches(range)) {
                    onPick!(range);
                  } else {
                    onLabelTap?.call();
                  }
                },
          child: CustomPaint(
            size: Size(axisWidth, height),
            painter: _TrackPainter(
                timeline: timeline,
                row: row,
                color: color,
                gridLines: gridLines,
                todayPosition: todayPosition,
                lineColor: ink.withValues(alpha: 0.06)),
          ),
        ),
      ]),
    );
  }
}

/// The events of a row on the axis, over the year lines and the gold today
/// line, which run unbroken from one row to the next.
class _TrackPainter extends CustomPainter {
  static const double _markHeight = 16;
  static const double _bandHeight = 7;

  /// Narrowest a mark or a band gets, so each one stays visible on a long
  /// axis.
  static const double _minMarkWidth = 3;
  static const double _minBandWidth = 6;

  /// How far an open period fades out: it has not ended.
  static const double _fade = 22;

  /// As on the activity calendar.
  static const List<double> _shades = [0.0, 0.35, 0.55, 0.78, 1.0];

  final Timeline timeline;
  final TimelineRow row;
  final Color color;
  final List<double> gridLines;
  final double? todayPosition;

  /// Faint ink of the current brightness.
  final Color lineColor;

  const _TrackPainter(
      {required this.timeline,
      required this.row,
      required this.color,
      required this.gridLines,
      required this.todayPosition,
      required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    void line(double position, Color color, double width) => canvas.drawLine(
        Offset(position * size.width, 0),
        Offset(position * size.width, size.height),
        Paint()
          ..color = color
          ..strokeWidth = width);
    for (final position in gridLines) {
      line(position, lineColor, 1);
    }
    if (todayPosition != null) {
      line(todayPosition!, palette.yellow.withValues(alpha: 0.7), 1.5);
    }

    Rect rect(DateTime from, DateTime until, double height, double minWidth,
        double gap) {
      final left = timeline.positionOf(from) * size.width;
      final right = timeline.positionOf(until) * size.width - gap;
      final width = math.max(right - left, minWidth);
      return Rect.fromLTWH(math.min(left, size.width - width),
          (size.height - height) / 2, width, height);
    }

    for (final span in row.spans) {
      final band = rect(span.start, span.end.add(const Duration(days: 1)),
          _bandHeight, _minBandWidth, 0);
      final fill = color.withValues(alpha: 0.5);
      final paint = Paint()..color = fill;
      if (span.isOngoing) {
        final double solid = 1 - math.min(_fade / band.width, 0.6);
        paint.shader = LinearGradient(
            colors: [fill, fill, fill.withValues(alpha: 0)],
            stops: [0, solid, 1]).createShader(band);
      }
      canvas.drawRRect(
          RRect.fromRectAndRadius(band, const Radius.circular(3.5)), paint);
    }

    // On a long axis a month is too thin to be seen: a mark then stands for
    // a quarter, half a year or a year, and takes more events to darken.
    final monthWidth = size.width / (timeline.years * 12);
    final step = const [1, 3, 6, 12].firstWhere(
        (months) => months * monthWidth >= _minMarkWidth,
        orElse: () => 12);
    final firstMonth = monthIndexOf(timeline.axisStart);
    final counts = <int, int>{};
    for (final MapEntry(:key, :value) in row.months.entries) {
      final mark = (key - firstMonth) ~/ step;
      counts[mark] = (counts[mark] ?? 0) + value;
    }
    for (final MapEntry(:key, :value) in counts.entries) {
      final year = timeline.axisStart.year;
      final mark = rect(
          DateTime.utc(year, 1 + key * step),
          DateTime.utc(year, 1 + (key + 1) * step),
          _markHeight,
          _minMarkWidth,
          1);
      final level = activityLevel((value / math.sqrt(step)).ceil());
      canvas.drawRRect(RRect.fromRectAndRadius(mark, const Radius.circular(2)),
          Paint()..color = color.withValues(alpha: _shades[level]));
    }
  }

  @override
  bool shouldRepaint(_TrackPainter oldDelegate) => true;
}
