import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/helpers/event_feed.dart';
import 'package:homl/helpers/localizations.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/list/view/event_feed.dart';
import 'package:homl/pages/list/view/feed_scroll_view.dart';

/// Three events a month, December 2002 back to January 2001: 24 months.
final events = [
  for (var month = 24; month >= 1; month--)
    for (final day in [20, 12, 3])
      Event(
          id: month * 100 + day,
          description: 'Event $month-$day',
          date: DateTime(2001, month, day),
          isOngoing: false,
          tags: [Tag(id: 1, tag: 'Climbing', idCategory: 2)]),
];

const listHeight = 600.0;

void main() {
  /// [touchSlop]: what an Android phone reports, null for Flutter's default.
  Future<void> pump(WidgetTester tester,
      {Object? search, double? touchSlop}) async {
    final feed = eventFeed(events);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            gestureSettings: DeviceGestureSettings(touchSlop: touchSlop)),
        child: child!,
      ),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            height: listHeight,
            child: FeedScrollView(
              headers: const [],
              feed: feed,
              search: search,
              itemBuilder: (context, item) => switch (item) {
                FeedMonth(:final month, :final count) =>
                  MonthHeader(month: month, count: count),
                FeedEvent(:final event, :final first, :final last) => EventRow(
                    event: event,
                    first: first,
                    last: last,
                    tagColorResolver: (_) => '#ccff90',
                    isDateTag: (_) => false),
              },
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  final bubble = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_MonthBubble');

  /// The finger's travel from one month to the next: 80 % of the list's
  /// height over the 23 steps of the history.
  const step = listHeight * 0.8 / 23;

  testWidgets('a drag on the days moves through the months, named by a bubble',
      (tester) async {
    await pump(tester);
    expect(find.text('December 2002'), findsOneWidget);

    // On the day of the first row.
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('20').first));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, step));
      await tester.pump();
    }

    // Six months back: the bubble names it and the list shows it on top.
    expect(find.text('June 2002'), findsNWidgets(2));
    await gesture.up();
    await tester.pumpAndSettle();

    // Let go: the bubble leaves, the list stays on the month.
    expect(bubble, findsNothing);
    expect(find.text('June 2002'), findsOneWidget);
    expect(tester.getTopLeft(find.text('June 2002')).dy, lessThan(40));
    expect(find.text('December 2002'), findsNothing);

    // The months above are still there, a scroll away.
    await tester.drag(find.text('June 2002'), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text('July 2002'), findsOneWidget);
  });

  // Android phones report a touch slop of 8, under Flutter's default of 18:
  // the list used to claim the drag before the rail did.
  testWidgets('the rail wins the drag over the list on a phone',
      (tester) async {
    await pump(tester, touchSlop: 8);

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('20').first));
    // A finger moves a few pixels per event.
    for (var moved = 0.0; moved < 6 * step; moved += step / 6) {
      await gesture.moveBy(const Offset(0, step / 6));
      await tester.pump();
    }

    expect(bubble, findsOneWidget);
    expect(find.text('June 2002'), findsNWidgets(2));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('June 2002')).dy, lessThan(40));
  });

  testWidgets('a drag on the cards scrolls the list as usual', (tester) async {
    await pump(tester);
    final before = tester.getTopLeft(find.text('Event 24-12')).dy;

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Event 24-20')));
    await gesture.moveBy(const Offset(0, -150));
    await tester.pump();

    expect(bubble, findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Event 24-12')).dy, lessThan(before));
    expect(find.text('November 2002'), findsOneWidget);
  });

  testWidgets('the end of the history fills the list to its bottom',
      (tester) async {
    await pump(tester);

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('20').first));
    for (var i = 0; i < 30; i++) {
      await gesture.moveBy(const Offset(0, step));
      await tester.pump();
    }
    expect(find.text('January 2001'), findsNWidgets(2));
    await gesture.up();
    await tester.pumpAndSettle();

    // The last row ends at the bottom of the list (its padding aside), the
    // months above it come down to fill the screen.
    final last = tester.getBottomLeft(find.text('Event 1-3')).dy;
    expect(last, greaterThan(listHeight - 80));
    expect(last, lessThanOrEqualTo(listHeight));
    expect(find.text('Event 2-3'), findsOneWidget);
  });

  testWidgets('a new search starts from the top again', (tester) async {
    await pump(tester, search: 'one');

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('20').first));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(0, step));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('December 2002'), findsNothing);

    await pump(tester, search: 'two');

    expect(find.text('December 2002'), findsOneWidget);
    expect(tester.getTopLeft(find.text('December 2002')).dy, greaterThan(0));
  });
}
