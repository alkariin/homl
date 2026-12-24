import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:homl/helpers/event_feed.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/pages/list/view/event_feed.dart';

/// The month a row of the list belongs to, laid on the row for the scrubber
/// to find under the finger (see [FeedScrollView]).
class _RailSpot {
  final DateTime month;

  const _RailSpot(this.month);
}

/// The event list of the Search tab under [headers] (the slivers above it:
/// "On this day", "Last time", the activity calendar), with the days and the
/// rail on the left working as a scrubber, as on a photo gallery's slider:
///
/// - a finger put down on the day column or the rail of a row (or on the
///   start of a month heading) and dragged moves through the months, a step
///   per month, the whole history spread over most of the list's height;
/// - each month reached is laid at the top of the list at once, and a bubble
///   next to the finger names it ("March 2019");
/// - letting go leaves the list there. Anywhere else, a drag scrolls as
///   usual.
///
/// To jump to a month far away without laying out every row in between, the
/// list is laid out from it: the month is the scroll view's `center`, the
/// rows above it are laid out upwards, lazily, like the ones below. The
/// month stays the anchor after the scrub (it is not a scroll offset); a new
/// search lifts it and starts again from the top.
class FeedScrollView extends StatefulWidget {
  final List<Widget> headers;
  final List<FeedItem> feed;
  final Widget Function(BuildContext context, FeedItem item) itemBuilder;

  /// Changes when the user changes the search: the list then starts from
  /// its top again.
  final Object? search;

  const FeedScrollView(
      {required this.headers,
      required this.feed,
      required this.itemBuilder,
      this.search,
      super.key});

  /// Width of the strip a scrub starts on: the list padding, the days and
  /// the rail.
  static double get stripWidth => feedPadding.left + EventRow.stripWidth;

  @override
  State<FeedScrollView> createState() => _FeedScrollViewState();
}

class _FeedScrollViewState extends State<FeedScrollView> {
  /// The longest step of the scrub, for a history of a few months only.
  static const double _maxStep = 48;

  /// The share of the list's height the whole history is spread over: a
  /// little room is left to start from the middle of the screen.
  static const double _track = 0.8;

  final ScrollController _controller = ScrollController();

  /// The part of the list laid out from the anchor down, and the scroll
  /// view's center while there is an anchor.
  final GlobalKey _tailKey = GlobalKey();

  /// The month the list is laid out from; null: from its top.
  DateTime? _anchor;

  /// Bumped to start the scroll view afresh (a new search after a scrub):
  /// an offset counted from an anchor means nothing without it.
  int _generation = 0;

  /// The month under the finger when it went down on the strip.
  DateTime? _downMonth;

  _Scrub? _scrub;

  @override
  void didUpdateWidget(covariant FeedScrollView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.search != oldWidget.search && _anchor != null) {
      _anchor = null;
      _generation++;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static DateTime _monthOf(FeedItem item) => switch (item) {
        FeedMonth(:final month) => month,
        FeedEvent(:final event) => DateTime(event.date.year, event.date.month),
      };

  /// Where the list is laid out from: the anchor's heading or, once the
  /// month has left the list (its events deleted, a refresh), the newest
  /// month older than it, or else the oldest.
  int? _anchorIndex(List<FeedItem> feed) {
    final anchor = _anchor;
    if (anchor == null) return null;
    var last = -1;
    for (var i = 0; i < feed.length; i++) {
      final item = feed[i];
      if (item is! FeedMonth) continue;
      if (!item.month.isAfter(anchor)) return i;
      last = i;
    }
    return last == -1 ? null : last;
  }

  /// The month of the row under [position] (global), when it is one.
  DateTime? _monthAt(Offset position) {
    final result = HitTestResult();
    RendererBinding.instance
        .hitTestInView(result, position, View.of(context).viewId);
    for (final entry in result.path) {
      final target = entry.target;
      if (target is RenderMetaData && target.metaData is _RailSpot) {
        return (target.metaData as _RailSpot).month;
      }
    }
    return null;
  }

  void _onScrubStart(DragStartDetails details) {
    final months = [
      for (final item in widget.feed)
        if (item is FeedMonth) item.month,
    ];
    final start = _downMonth == null ? -1 : months.indexOf(_downMonth!);
    final box = context.findRenderObject() as RenderBox?;
    if (start == -1 || box == null) return;
    final step = months.length < 2
        ? _maxStep
        : math.min(_maxStep, box.size.height * _track / (months.length - 1));
    setState(() {
      _scrub = _Scrub(
          months: months,
          start: start,
          startY: details.globalPosition.dy,
          step: step,
          y: box.globalToLocal(details.globalPosition).dy);
    });
  }

  void _onScrubUpdate(DragUpdateDetails details) {
    final scrub = _scrub;
    final box = context.findRenderObject() as RenderBox?;
    if (scrub == null || box == null) return;
    final steps =
        ((details.globalPosition.dy - scrub.startY) / scrub.step).round();
    final index = (scrub.start + steps).clamp(0, scrub.months.length - 1);
    final reached = index != scrub.index;
    setState(() {
      scrub.y = box.globalToLocal(details.globalPosition).dy;
      if (reached) {
        scrub.index = index;
        _anchor = scrub.months[index];
      }
    });
    if (reached) {
      // The anchor's top at the top of the list: the rebuild laying the
      // list out from it comes in the same frame.
      if (_controller.hasClients) _controller.jumpTo(0);
      HapticFeedback.selectionClick();
    }
  }

  void _onScrubEnd() {
    if (_scrub == null) return;
    setState(() => _scrub = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => _fillTail());
  }

  /// A month near the end of the history, laid at the top, may leave the
  /// bottom of the list empty: the months above it come down to fill it,
  /// as a scroll to the end of the list would show them.
  void _fillTail() {
    if (!mounted || _anchor == null || !_controller.hasClients) return;
    final tail = _tailKey.currentContext?.findRenderObject();
    final extent = tail is RenderSliver ? tail.geometry?.scrollExtent : null;
    if (extent == null) return;
    final position = _controller.position;
    final target =
        math.max(extent - position.viewportDimension, position.minScrollExtent);
    if (target < position.pixels) {
      _controller.animateTo(target,
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = widget.feed;
    final anchorIndex = _anchorIndex(feed);

    // Every row carries its month for the scrubber; translucent, so a touch
    // between the day and the rail finds it too.
    Widget item(FeedItem entry) => MetaData(
          metaData: _RailSpot(_monthOf(entry)),
          behavior: HitTestBehavior.translucent,
          child: widget.itemBuilder(context, entry),
        );

    final list = CustomScrollView(
      key: ValueKey(_generation),
      controller: _controller,
      center: anchorIndex == null ? null : _tailKey,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        ...widget.headers,
        if (anchorIndex == null)
          SliverPadding(
            padding: feedPadding,
            sliver: SliverList.builder(
              itemCount: feed.length,
              itemBuilder: (context, index) => item(feed[index]),
            ),
          )
        else ...[
          // Above the anchor, laid out upwards from it: its first child is
          // the row just above the anchor.
          SliverPadding(
            padding: feedPadding.copyWith(bottom: 0),
            sliver: SliverList.builder(
              itemCount: anchorIndex,
              itemBuilder: (context, index) =>
                  item(feed[anchorIndex - 1 - index]),
            ),
          ),
          SliverPadding(
            key: _tailKey,
            padding: feedPadding.copyWith(top: 0),
            sliver: SliverList.builder(
              itemCount: feed.length - anchorIndex,
              itemBuilder: (context, index) => item(feed[anchorIndex + index]),
            ),
          ),
        ],
      ],
    );

    final scrub = _scrub;
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        children: [
          list,
          // Over the days and the rail. It only claims a drag started on a
          // row (see _RailDragRecognizer): the headers above the list, and
          // the taps, go through.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: FeedScrollView.stripWidth,
            child: RawGestureDetector(
              behavior: HitTestBehavior.translucent,
              gestures: {
                _RailDragRecognizer:
                    GestureRecognizerFactoryWithHandlers<_RailDragRecognizer>(
                  () => _RailDragRecognizer(),
                  (recognizer) => recognizer
                    ..monthAt = ((position) => _downMonth = _monthAt(position))
                    // The device's touch slop, as the list's own drag uses:
                    // with Flutter's default, longer than a phone's, the
                    // list would claim every drag first.
                    ..gestureSettings =
                        MediaQuery.maybeGestureSettingsOf(context)
                    // The steps count from where the finger went down.
                    ..dragStartBehavior = DragStartBehavior.down
                    ..onStart = _onScrubStart
                    ..onUpdate = _onScrubUpdate
                    ..onEnd = ((_) => _onScrubEnd())
                    ..onCancel = _onScrubEnd,
                ),
              },
            ),
          ),
          if (scrub != null)
            Positioned(
              left: FeedScrollView.stripWidth + 6,
              top: (scrub.y - _MonthBubble.height / 2).clamp(
                  8, math.max(8, constraints.maxHeight - _MonthBubble.height)),
              child: IgnorePointer(
                  child: _MonthBubble(month: scrub.months[scrub.index])),
            ),
        ],
      ),
    );
  }
}

/// A scrub under way: the months of the list (newest first), the one it
/// started from and the one reached, and where the finger is.
class _Scrub {
  final List<DateTime> months;
  final int start;

  /// Where the finger went down, globally: the steps count from there.
  final double startY;

  /// The finger's travel from one month to the next.
  final double step;

  int index;

  /// The finger, in the list's coordinates: the bubble follows it.
  double y;

  _Scrub(
      {required this.months,
      required this.start,
      required this.startY,
      required this.step,
      required this.y})
      : index = start;
}

/// A vertical drag that only starts on a row of the list: [monthAt] tells
/// whether the finger went down on one.
class _RailDragRecognizer extends VerticalDragGestureRecognizer {
  DateTime? Function(Offset position) monthAt = (_) => null;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      super.isPointerAllowed(event) && monthAt(event.position) != null;
}

/// The month and year the scrub has reached, next to the finger.
class _MonthBubble extends StatelessWidget {
  static const double height = 40;

  final DateTime month;

  const _MonthBubble({required this.month});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    return Container(
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        // The page's ink as the fill: it stands out on the cards in both
        // themes.
        color: context.homl.ink,
        borderRadius: BorderRadius.circular(height / 2),
        boxShadow: [
          BoxShadow(
              color: context.homl.shadow,
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      // intl writes French month names in lowercase: capitalized, as the
      // headings are.
      child: Text(
        toBeginningOfSentenceCase(
            DateFormat.yMMMM(locale).format(month), locale),
        style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.homl.card),
      ),
    );
  }
}
