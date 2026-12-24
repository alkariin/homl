import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';

import 'package:homl/components/tag.dart' as components;
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/data/models/tag_group.dart';
import 'package:homl/data/sync/offline_writes.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/localizations.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/list/bloc/list_cubit.dart';
import 'package:homl/pages/list/list.dart';
import 'package:homl/pages/list/view/event_feed.dart';
import 'package:homl/pages/list/view/group_mode_pill.dart';
import 'package:homl/pages/list/view/activity_calendar.dart';
import 'package:homl/pages/list/view/last_time_summary.dart';
import 'package:homl/pages/list/view/on_this_day_strip.dart';
import 'package:homl/pages/list/view/ongoing_panel.dart';
import 'package:homl/pages/list/view/period_timeline.dart';

class MockHomeCubit extends MockCubit<HomeState> implements HomeCubit {}

/// The page reads the real clock: the dates are built around it. On 29
/// February the anniversary is four years back, the only one that keeps it.
final now = DateTime.now();
final anniversary = DateTime(
    now.month == 2 && now.day == 29 ? now.year - 4 : now.year - 2,
    now.month,
    now.day);

final dentist = Tag(id: 1, tag: 'Dentist', idCategory: 2);
final cinema = Tag(id: 2, tag: 'Cinema', idCategory: 2);

Event eventOn(int id, DateTime date, List<Tag> tags) => Event(
    id: id, description: 'Event $id', date: date, isOngoing: false, tags: tags);

void main() {
  final categories = [
    Category(
        id: 2,
        category: 'Others',
        color: '#e8eaed',
        isLocked: true,
        kind: CategoryKind.other,
        tags: [dentist, cinema]),
  ];

  late MockHomeCubit homeCubit;
  late ListCubit listCubit;

  setUpAll(() {
    registerFallbackValue(eventOn(0, DateTime(2000), const []));
    registerFallbackValue(DateTime(2000));
  });

  Future<void> pumpPage(WidgetTester tester, List<Event> events,
      {List<Category>? withCategories}) async {
    final shown = withCategories ?? categories;
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: HomeState.initial('user').copyWith(
            events: events,
            categories: shown,
            allTagsMap: {
              for (final category in shown)
                for (final tag in category.tags)
                  tag.tag:
                      TagView(tag.id, category.color, tag.tag, category.id),
            },
            initialized: true));
    listCubit = ListCubit(homeCubit);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: MultiBlocProvider(
          providers: [
            BlocProvider<HomeCubit>.value(value: homeCubit),
            BlocProvider<ListCubit>.value(value: listCubit),
          ],
          child: const ListPage(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  tearDown(() => listCubit.close());

  testWidgets('the whole list opens on the events of this day', (tester) async {
    await pumpPage(tester, [
      eventOn(1, anniversary, [cinema]),
      eventOn(2, DateTime(2001, 1, 1), [dentist]),
    ]);

    expect(find.byType(OnThisDayStrip), findsOneWidget);
    expect(find.text('On this day'), findsOneWidget);
    // Once in the strip, once in the list below it.
    expect(find.text('Event 1'), findsNWidgets(2));
    expect(find.byType(LastTimeSummary), findsNothing);
  });

  testWidgets(
      'a tap on a month heading folds its events away, a second '
      'brings them back', (tester) async {
    await pumpPage(tester, [
      eventOn(1, DateTime(2001, 2, 10), [cinema]),
      eventOn(2, DateTime(2001, 1, 1), [dentist]),
    ]);
    expect(find.text('Event 1'), findsOneWidget);

    await tester.tap(find.text('February 2001'));
    await tester.pumpAndSettle();

    expect(find.text('Event 1'), findsNothing);
    expect(find.text('Event 2'), findsOneWidget);
    expect(listCubit.state.collapsed, {DateTime(2001, 2)});

    await tester.tap(find.text('February 2001'));
    await tester.pumpAndSettle();

    expect(find.text('Event 1'), findsOneWidget);
  });

  group('a tag group in the search', () {
    final persons = [
      Category(
          id: 3,
          category: 'Persons',
          color: '#60ccff',
          isLocked: false,
          kind: CategoryKind.person,
          tags: [
            Tag(id: 10, tag: 'Alice', idCategory: 3),
            Tag(id: 11, tag: 'Bob', idCategory: 3),
          ],
          groups: [
            TagGroup(id: 5, name: 'Family', members: [10, 11])
          ]),
      ...categories,
    ];
    final alice = persons.first.tags[0];
    final bob = persons.first.tags[1];

    testWidgets('is one chip, with one of its tags, then all of them',
        (tester) async {
      await pumpPage(
          tester,
          [
            eventOn(1, DateTime(2001, 3, 1), [alice]),
            eventOn(2, DateTime(2001, 2, 1), [alice, bob]),
            eventOn(3, DateTime(2001, 1, 1), [dentist]),
          ],
          withCategories: persons);

      await tester.enterText(find.byType(TextField), 'fam');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Family'));
      await tester.pumpAndSettle();

      expect(listCubit.state.terms, [const SearchTerm('Family', group: true)]);
      final chip = tester.widget<components.Tag>(
          find.widgetWithText(components.Tag, 'Family'));
      expect(chip.isGroup, isTrue);
      expect(chip.color, '#60ccff');
      expect(find.text('Event 1'), findsOneWidget);
      expect(find.text('Event 2'), findsOneWidget);
      expect(find.text('Event 3'), findsNothing);

      // The pill switches to all of its tags.
      expect(find.text('any'), findsOneWidget);
      await tester.tap(find.byType(GroupModePill));
      await tester.pumpAndSettle();
      expect(find.text('all'), findsOneWidget);
      expect(find.text('Event 1'), findsNothing);
      expect(find.text('Event 2'), findsOneWidget);

      // The chip still removes the filter.
      await tester.tap(find.widgetWithText(components.Tag, 'Family'));
      await tester.pumpAndSettle();
      expect(listCubit.state.terms, isEmpty);
      expect(find.byType(GroupModePill), findsNothing);
    });

    testWidgets('excluded, has no pill', (tester) async {
      await pumpPage(
          tester,
          [
            eventOn(3, DateTime(2001, 1, 1), [dentist])
          ],
          withCategories: persons);

      await tester.enterText(find.byType(TextField), '-family');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(listCubit.state.terms,
          [const SearchTerm('Family', group: true, exclude: true)]);
      expect(find.byType(GroupModePill), findsNothing);
      expect(find.text('Event 3'), findsOneWidget);
    });

    testWidgets('picked in the sheet, is one filter too', (tester) async {
      await pumpPage(
          tester,
          [
            eventOn(3, DateTime(2001, 1, 1), [dentist])
          ],
          withCategories: persons);

      await tester.tap(find.byTooltip('Browse tags'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Persons'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(components.Tag, 'Family'));
      await tester.pumpAndSettle();

      expect(listCubit.state.terms, [const SearchTerm('Family', group: true)]);
    });
  });

  group('a whole category in the search', () {
    final alice = Tag(id: 10, tag: 'Alice', idCategory: 3);
    final january = Tag(id: 20, tag: 'January', idCategory: 1);
    final withPersons = [
      Category(
          id: 1,
          category: 'Dates',
          color: '#D3A934',
          isLocked: true,
          kind: CategoryKind.date,
          tags: [january]),
      Category(
          id: 3,
          category: 'Persons',
          color: '#60ccff',
          isLocked: false,
          kind: CategoryKind.person,
          tags: [alice, Tag(id: 11, tag: 'Bob', idCategory: 3)]),
      ...categories,
    ];
    final events = [
      eventOn(1, DateTime(2001, 3, 1), [alice]),
      eventOn(2, DateTime(2001, 1, 1), [dentist]),
    ];
    const persons = SearchTerm('Persons', category: true);

    testWidgets('typed, is one chip finding any of its tags', (tester) async {
      await pumpPage(tester, events, withCategories: withPersons);

      await tester.enterText(find.byType(TextField), 'pers');
      await tester.pumpAndSettle();
      expect(find.text('all 2 tags'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Persons').first);
      await tester.pumpAndSettle();

      expect(listCubit.state.terms, [persons]);
      final chip = tester.widget<components.Tag>(
          find.widgetWithText(components.Tag, 'Persons'));
      expect(chip.isCategory, isTrue);
      expect(chip.color, '#60ccff');
      expect(find.byType(GroupModePill), findsNothing);
      expect(find.text('Event 1'), findsOneWidget);
      expect(find.text('Event 2'), findsNothing);

      // A tap on the chip removes the filter.
      await tester.tap(find.widgetWithText(components.Tag, 'Persons'));
      await tester.pumpAndSettle();
      expect(listCubit.state.terms, isEmpty);
    });

    testWidgets('Dates is not offered: every event has some', (tester) async {
      await pumpPage(tester, events, withCategories: withPersons);

      await tester.enterText(find.byType(TextField), 'dates');
      await tester.pumpAndSettle();
      // Its tags are.
      expect(find.widgetWithText(ListTile, 'January'), findsOneWidget);
      expect(find.byType(ListTile), findsOneWidget);
    });

    testWidgets('picked in the sheet with its All pill', (tester) async {
      await pumpPage(tester, events, withCategories: withPersons);

      await tester.tap(find.byTooltip('Browse tags'));
      await tester.pumpAndSettle();
      // Persons and Others, not Dates.
      final pills = find.byTooltip('Search the whole category');
      expect(pills, findsNWidgets(2));
      await tester.tap(pills.first);
      await tester.pumpAndSettle();

      expect(find.byTooltip('Search the whole category'), findsNothing);
      expect(listCubit.state.terms, [persons]);
    });
  });

  group('the Ongoing panel', () {
    Event openSince(int id, DateTime date, List<Tag> tags) => Event(
        id: id,
        description: 'Event $id',
        date: date,
        isOngoing: true,
        tags: tags);

    final today = DateTime(now.year, now.month, now.day);
    final week = today.subtract(const Duration(days: 7));

    testWidgets('opens the whole list with what goes on, each with an End',
        (tester) async {
      await pumpPage(tester, [
        openSince(1, week, [dentist]),
        eventOn(2, DateTime(2001, 1, 1), [cinema]),
        openSince(3, DateTime(now.year + 1, 1, 1), [cinema]),
      ], withCategories: [
        // A Dates category of its own: without one, the first category is
        // taken for it (the legacy rule) and Dentist would read as a date.
        Category(
            id: 1,
            category: 'Dates',
            color: '#ffff60',
            isLocked: true,
            kind: CategoryKind.date,
            tags: const []),
        ...categories,
      ]);

      expect(find.byType(OngoingPanel), findsOneWidget);
      final panel = find.byType(OngoingPanel);
      // Called by its tags, with the time gone by; the period starting next
      // year is not going on yet.
      expect(find.descendant(of: panel, matching: find.text('Dentist')),
          findsOneWidget);
      expect(
          find.descendant(
              of: panel, matching: find.textContaining('for 7 days · ')),
          findsOneWidget);
      expect(find.descendant(of: panel, matching: find.text('End')),
          findsOneWidget);
    });

    testWidgets('End closes the event today and offers to take it back',
        (tester) async {
      final event = openSince(1, week, [dentist]);
      await pumpPage(tester, [event]);
      when(() => homeCubit.endEvent(any(), any()))
          .thenAnswer((_) async => WriteOutcome.sent);
      when(() => homeCubit.setPeriod(any(),
              endDate: any(named: 'endDate'),
              isOngoing: any(named: 'isOngoing')))
          .thenAnswer((_) async => WriteOutcome.sent);

      await tester.tap(find.text('End'));
      await tester.pumpAndSettle();

      final ended = verify(() => homeCubit.endEvent(event, captureAny()))
          .captured
          .single as DateTime;
      expect(DateTime(ended.year, ended.month, ended.day), today);
      expect(find.text('Ended today'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      verify(() => homeCubit.setPeriod(event, isOngoing: true)).called(1);
    });

    testWidgets('past three rows, the others unfold on demand', (tester) async {
      await pumpPage(tester, [
        for (var id = 1; id <= 5; id++)
          openSince(id, week.subtract(Duration(days: id)), [dentist]),
      ]);
      final ends = find.descendant(
          of: find.byType(OngoingPanel), matching: find.text('End'));

      expect(ends, findsNWidgets(3));
      expect(
          find.descendant(
              of: find.byType(OngoingPanel), matching: find.text('5')),
          findsOneWidget);

      await tester.tap(find.text('2 more'));
      await tester.pumpAndSettle();
      expect(ends, findsNWidgets(5));

      await tester.tap(find.text('Show less'));
      await tester.pumpAndSettle();
      expect(ends, findsNWidgets(3));
    });

    testWidgets('a search leaves it out', (tester) async {
      await pumpPage(tester, [
        openSince(1, week, [dentist])
      ]);

      listCubit.addTypedTerm('dentist');
      await tester.pumpAndSettle();

      expect(find.byType(OngoingPanel), findsNothing);
    });

    testWidgets('nothing going on, no panel', (tester) async {
      await pumpPage(tester, [
        eventOn(2, DateTime(2001, 1, 1), [dentist])
      ]);

      expect(find.byType(OngoingPanel), findsNothing);
    });
  });

  testWidgets('no strip without a memory', (tester) async {
    await pumpPage(tester, [
      eventOn(2, DateTime(2001, 1, 1), [dentist])
    ]);

    expect(find.byType(OnThisDayStrip), findsNothing);
  });

  testWidgets('a search trades the strip for its last time', (tester) async {
    await pumpPage(tester, [
      eventOn(1, anniversary, [cinema]),
      eventOn(2, DateTime(2001, 1, 1), [dentist]),
      eventOn(3, DateTime(2003, 6, 2), [dentist]),
    ]);

    listCubit.addTypedTerm('dentist');
    await tester.pumpAndSettle();

    expect(find.byType(OnThisDayStrip), findsNothing);
    expect(find.byType(LastTimeSummary), findsOneWidget);
    expect(find.text('2 events · none this year'), findsOneWidget);
  });

  testWidgets('a search with no past result says nothing', (tester) async {
    await pumpPage(tester, [
      eventOn(4, DateTime(now.year + 1, 1, 1), [dentist]),
    ]);

    listCubit.addTypedTerm('Dentist');
    await tester.pumpAndSettle();

    expect(find.text('Event 4'), findsOneWidget);
    expect(find.byType(LastTimeSummary), findsNothing);
  });

  group('the search field', () {
    final events = [
      eventOn(1, DateTime(2001, 1, 1), [dentist]),
      eventOn(2, DateTime(2003, 6, 2), [cinema]),
    ];

    components.Tag chipLabelled(WidgetTester tester, String label) =>
        tester.widget<components.Tag>(find.ancestor(
            of: find.text(label), matching: find.byType(components.Tag)));

    testWidgets('a tap anywhere else puts the keyboard away', (tester) async {
      await pumpPage(tester, events);
      bool focused() => tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode
          .hasFocus;

      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(focused(), isTrue);

      await tester.tapAt(const Offset(4, 596));
      await tester.pump();
      expect(focused(), isFalse);
    });

    testWidgets('picking a suggestion is not a tap elsewhere', (tester) async {
      await pumpPage(tester, events);

      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'denti');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dentist').last);
      await tester.pumpAndSettle();

      expect(listCubit.state.terms, [const SearchTerm('Dentist')]);
    });

    testWidgets('a typed - excludes the tag', (tester) async {
      await pumpPage(tester, events);

      await tester.enterText(find.byType(TextField), '-dentist');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(
          listCubit.state.terms, [const SearchTerm('Dentist', exclude: true)]);
      expect(chipLabelled(tester, 'Dentist').excluded, isTrue);
      expect(find.text('Event 1'), findsNothing);
      expect(find.text('Event 2'), findsOneWidget);
    });

    testWidgets('a term naming no tag is a text chip, in quotes',
        (tester) async {
      await pumpPage(tester, events);

      await tester.enterText(find.byType(TextField), 'event 2');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final chip = chipLabelled(tester, '\u201cevent 2\u201d');
      expect(chip.color, '#e8eaed');
      expect(chip.excluded, isFalse);
      // The description matched, not a tag.
      expect(find.text('Event 2'), findsOneWidget);
      expect(find.text('Event 1'), findsNothing);

      // A tap on the chip takes the term away.
      await tester.tap(find.text('\u201cevent 2\u201d'));
      await tester.pumpAndSettle();
      expect(listCubit.state.terms, isEmpty);
    });

    testWidgets('the range is a chip of its own, a tap lifts it',
        (tester) async {
      await pumpPage(tester, events);

      listCubit
          .setRange(DayRange(DateTime(2003, 1, 1), DateTime(2003, 12, 31)));
      await tester.pumpAndSettle();

      final label = find.text('Jan 1, 2003 \u2013 Dec 31, 2003');
      expect(label, findsOneWidget);
      expect(chipLabelled(tester, 'Jan 1, 2003 \u2013 Dec 31, 2003').isDate,
          isTrue);
      expect(find.text('Event 1'), findsNothing);
      expect(find.text('Event 2'), findsOneWidget);

      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(listCubit.state.range, isNull);
      expect(find.text('Event 1'), findsOneWidget);
    });
  });

  group('the timeline', () {
    // A Dates category first, as on a real account: the date tags are told
    // apart by their category.
    final dates = Category(
        id: 1,
        category: 'Dates',
        color: '#D3A934',
        isLocked: true,
        kind: CategoryKind.date,
        tags: []);
    final lisbon = Tag(id: 5, tag: 'Lisbon', idCategory: 3);
    final places = Category(
        id: 3,
        category: 'Places',
        color: '#ccff90',
        isLocked: false,
        kind: CategoryKind.custom,
        tags: [lisbon]);
    final withPlaces = [dates, places, ...categories];

    Event period(int id, DateTime date, List<Tag> tags,
            {DateTime? end, bool ongoing = false, String text = ''}) =>
        Event(
            id: id,
            description: text,
            date: date,
            endDate: end,
            isOngoing: ongoing,
            tags: tags);

    Future<void> pumpTimeline(WidgetTester tester, List<Event> events) async {
      await pumpPage(tester, events, withCategories: withPlaces);
      listCubit.toggleTimeline();
      await tester.pumpAndSettle();
    }

    testWidgets('takes the place of the list and of the strip', (tester) async {
      await pumpTimeline(tester, [
        eventOn(1, anniversary, [cinema]),
        period(2, DateTime(2019, 3, 1), [lisbon],
            end: DateTime(2021, 6, 30), text: 'Moved'),
      ]);

      expect(find.byType(PeriodTimeline), findsOneWidget);
      expect(find.byType(OnThisDayStrip), findsNothing);
      expect(find.byType(EventRow), findsNothing);
      expect(find.text('Lisbon'), findsOneWidget);
      expect(find.text('2 years'), findsOneWidget);
      expect(find.text('1 single-day event is not shown'), findsOneWidget);

      // And back.
      listCubit.toggleTimeline();
      await tester.pumpAndSettle();
      expect(find.byType(PeriodTimeline), findsNothing);
      expect(find.byType(OnThisDayStrip), findsOneWidget);
    });

    testWidgets('a row is called by its tags, its description, its dates',
        (tester) async {
      await pumpTimeline(tester, [
        period(1, DateTime(2019, 3, 1), [lisbon], end: DateTime(2021, 6, 30)),
        period(2, DateTime(2015, 9, 1), [],
            end: DateTime(2016, 6, 30), text: 'Gap year\nthen more'),
        period(3, DateTime(2021, 3, 3), [], end: DateTime(2021, 6, 1)),
        period(4, DateTime(2024, 5, 1), [], ongoing: true),
      ]);

      expect(find.text('Lisbon'), findsOneWidget);
      expect(find.text('Gap year'), findsOneWidget);
      expect(find.text('Mar 2021 – Jun 2021'), findsOneWidget);
      expect(find.text('May 2024 – Ongoing'), findsOneWidget);
      expect(find.textContaining('single-day'), findsNothing);
    });

    testWidgets('a tap on a row opens its event', (tester) async {
      await pumpTimeline(tester, [
        period(1, DateTime(2019, 3, 1), [lisbon],
            end: DateTime(2021, 6, 30), text: 'Moved for the job'),
      ]);
      expect(find.text('Moved for the job'), findsNothing);

      await tester.tap(find.text('Lisbon'));
      await tester.pumpAndSettle();

      expect(find.text('Moved for the job'), findsOneWidget);
    });

    testWidgets('follows the search', (tester) async {
      await pumpTimeline(tester, [
        period(1, DateTime(2019, 3, 1), [lisbon], end: DateTime(2021, 6, 30)),
        period(2, DateTime(2010, 1, 1), [cinema], end: DateTime(2012, 1, 1)),
      ]);
      expect(find.text('Cinema'), findsOneWidget);

      listCubit.addTypedTerm('Lisbon');
      await tester.pumpAndSettle();

      expect(find.text('Lisbon'), findsWidgets);
      expect(find.text('Cinema'), findsNothing);
    });

    testWidgets('without a period, says what makes one', (tester) async {
      await pumpTimeline(tester, [
        eventOn(1, DateTime(2001, 1, 1), [cinema])
      ]);

      expect(
          find.text('No period here. An event with an end date, or still '
              'ongoing, shows up on the timeline.'),
          findsOneWidget);
    });
  });

  group('the activity calendar', () {
    final day = DateTime(now.year, now.month, now.day);
    // The tooltip of the day square, as the calendar names it.
    String squareOf(int count) =>
        '${count == 1 ? '1 event' : '$count events'} · '
        '${DateFormat.yMMMEd('en').format(DateTime.utc(day.year, day.month, day.day))}';

    testWidgets('comes with a search, not on the whole list', (tester) async {
      await pumpPage(tester, [
        eventOn(1, day, [dentist])
      ]);
      expect(find.byType(ActivityCalendar), findsNothing);

      listCubit.addTypedTerm('dentist');
      await tester.pumpAndSettle();

      expect(find.byType(ActivityCalendar), findsOneWidget);
      expect(find.byTooltip(squareOf(1)), findsOneWidget);
    });

    testWidgets('a tap on a day narrows the search to it, a second lifts it',
        (tester) async {
      await pumpPage(tester, [
        eventOn(1, day, [dentist]),
        eventOn(2, DateTime(2001, 1, 1), [dentist]),
      ]);
      listCubit.addTypedTerm('dentist');
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip(squareOf(1)));
      await tester.pumpAndSettle();

      expect(listCubit.state.range, DayRange(day, day));
      expect(find.text('Event 1'), findsOneWidget);
      expect(find.text('Event 2'), findsNothing);
      // The calendar still shows the whole search.
      expect(find.byType(ActivityCalendar), findsOneWidget);

      await tester.tap(find.byTooltip(squareOf(1)));
      await tester.pumpAndSettle();
      expect(listCubit.state.range, isNull);
    });
  });
}
