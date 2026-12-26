import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'package:homl/components/tag.dart' as components;
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/data/models/tag_group.dart';
import 'package:homl/data/repositories/events.repository.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/data/repositories/tags.repository.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/localizations.dart';
import 'package:homl/helpers/tag_usage.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/categories/categories.dart';
import 'package:homl/pages/categories/view/category_page.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/home/view/home.dart';
import 'package:homl/pages/insert/bloc/insert_cubit.dart';
import 'package:homl/pages/list/bloc/list_cubit.dart';

class MockHomeCubit extends MockCubit<HomeState> implements HomeCubit {}

class MockEventsRepository extends Mock implements EventsRepository {}

class MockTagsRepository extends Mock implements TagsRepository {}

class MockSettingsRepository extends Mock implements SettingsRepository {}

final december = Tag(id: 1, tag: 'December', idCategory: 1);
final alice = Tag(id: 10, tag: 'Alice', idCategory: 2);
final ali = Tag(id: 11, tag: 'Ali', idCategory: 2, idParentTag: 10);
final bob = Tag(id: 12, tag: 'Bob', idCategory: 2);
final carol = Tag(id: 13, tag: 'Carol', idCategory: 2);
final football = Tag(id: 20, tag: 'Football', idCategory: 3);

final dates = Category(
    id: 1,
    category: 'Dates',
    color: '#ffff60',
    isLocked: true,
    kind: CategoryKind.date,
    tags: [december]);
final persons = Category(
    id: 2,
    category: 'Persons',
    color: '#60ccff',
    isLocked: false,
    kind: CategoryKind.person,
    tags: [
      alice,
      ali,
      bob,
      carol
    ],
    groups: [
      TagGroup(id: 5, name: 'Family', members: [10, 12])
    ]);
final hobbies = Category(
    id: 3,
    category: 'Hobbies',
    color: '#f28b82',
    isLocked: false,
    kind: CategoryKind.custom,
    tags: [football]);
final others = Category(
    id: 4,
    category: 'Others',
    color: '#999999',
    isLocked: true,
    kind: CategoryKind.other,
    tags: []);

Event event(int id, List<Tag> tags) => Event(
    id: id,
    description: 'event $id',
    date: DateTime(2026, 12, id),
    isOngoing: false,
    tags: [...tags, december]);

/// Carol is on three events, Alice on one (by her synonym), Bob on none.
final events = [
  event(1, [carol]),
  event(2, [carol, ali]),
  event(3, [carol]),
  event(4, [football]),
];

void main() {
  late MockHomeCubit homeCubit;
  late StreamController<HomeState> states;
  late HomeState state;
  late List<Category> shown;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    homeCubit = MockHomeCubit();
    states = StreamController<HomeState>.broadcast();
    state = HomeState.initial('user').copyWith(
        events: events,
        categories: [dates, persons, hobbies, others],
        initialized: true);
    whenListen(homeCubit, states.stream, initialState: state);
    when(() => homeCubit.createCategory(any(), any())).thenAnswer((_) async {});
    shown = [];
  });

  tearDown(() => states.close());

  Widget app(Widget home, {Locale locale = const Locale('en')}) =>
      BlocProvider<HomeCubit>.value(
        value: homeCubit,
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      );

  Future<void> openTab(WidgetTester tester, {Locale? locale}) async {
    await tester.pumpWidget(app(
        Scaffold(body: CategoriesPage(onShowEvents: shown.add)),
        locale: locale ?? const Locale('en')));
    await tester.pumpAndSettle();
  }

  Future<void> openPage(WidgetTester tester, String category) async {
    await openTab(tester);
    await tester.tap(find.text(category));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryPage), findsOneWidget);
  }

  /// The tags of the page, as they are laid out.
  List<String> chips(WidgetTester tester) => [
        for (final chip
            in tester.widgetList<components.Tag>(find.byType(components.Tag)))
          chip.text
      ];

  group('the tiles', () {
    testWidgets('show the most used tags, synonyms counted with theirs',
        (tester) async {
      await openTab(tester);

      expect(find.text('Carol, Alice, Bob'), findsOneWidget);
      // The main tags only.
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Football'), findsOneWidget);
    });

    testWidgets('come with Dates last, and without an empty Others',
        (tester) async {
      await openTab(tester);

      Offset at(String name) => tester.getTopLeft(find.text(name));
      expect(find.text('Others'), findsNothing);
      final reading = ['Persons', 'Hobbies', 'Dates', 'New'].map(at).toList()
        ..sort((a, b) =>
            a.dy != b.dy ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx));
      expect(reading.first, at('Persons'));
      expect(at('Dates').dy >= at('Hobbies').dy, isTrue);
    });

    testWidgets('are two in a row on a phone, 68 high', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openTab(tester);

      Rect tile(String name) => tester.getRect(
          find.ancestor(of: find.text(name), matching: find.byType(InkWell)));
      expect(tile('Persons').height, 68);
      expect(tile('Hobbies').top, tile('Persons').top);
      expect(tile('Hobbies').left, greaterThan(tile('Persons').right));
      expect(tile('Dates').top, greaterThan(tile('Persons').bottom));
    });

    testWidgets('fit a larger text size', (tester) async {
      tester.view.physicalSize = const Size(360, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      // An overflow would fail the test.
      await openPage(tester, 'Persons');
    });

    testWidgets('the last one creates a category', (tester) async {
      await openTab(tester);
      await tester.tap(find.text('New'));
      await tester.pumpAndSettle();

      expect(find.text('New category'), findsWidgets);
      await tester.enterText(find.byType(TextField).last, 'Trips');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      verify(() => homeCubit.createCategory('Trips', any())).called(1);
    });
  });

  group('finding a tag in the tab', () {
    testWidgets('by a synonym, under its category', (tester) async {
      await openTab(tester);
      await tester.enterText(find.byType(TextField), 'ali');
      await tester.pumpAndSettle();

      expect(chips(tester), ['Alice']);
      expect(find.text('Persons'), findsOneWidget);
      expect(find.text('Hobbies'), findsNothing);

      await tester.tap(find.widgetWithText(components.Tag, 'Alice'));
      await tester.pumpAndSettle();
      expect(find.text('Rename tag'), findsOneWidget);
    });

    testWidgets('a category is found by its name, and opens', (tester) async {
      await openTab(tester);
      await tester.enterText(find.byType(TextField), 'hobb');
      await tester.pumpAndSettle();

      expect(chips(tester), isEmpty);
      await tester.tap(find.text('Hobbies'));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPage), findsOneWidget);
    });

    testWidgets('nothing found is said, the cross brings the tiles back',
        (tester) async {
      await openTab(tester);
      await tester.enterText(find.byType(TextField), 'nobody');
      await tester.pumpAndSettle();
      expect(find.text('No tag found'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear text'));
      await tester.pumpAndSettle();
      expect(find.text('Persons'), findsOneWidget);
    });
  });

  group("a category's page", () {
    testWidgets('leads to its events, once closed', (tester) async {
      await openPage(tester, 'Persons');

      expect(find.text('3 tags, 1 group'), findsOneWidget);
      await tester.tap(find.text('Show the 3 events'));
      await tester.pumpAndSettle();

      expect(find.byType(CategoryPage), findsNothing);
      expect(shown, [persons]);
    });

    testWidgets('lines up the end of its headings', (tester) async {
      await openPage(tester, 'Persons');

      final chevrons = find.byIcon(Icons.expand_more);
      expect(chevrons, findsNWidgets(2));
      expect(tester.getCenter(chevrons.first).dx,
          tester.getCenter(chevrons.last).dx);
    });

    testWidgets('of Dates, only lists its tags', (tester) async {
      await openPage(tester, 'Dates');

      expect(chips(tester), ['December']);
      expect(find.textContaining('Show the'), findsNothing);
      expect(find.byTooltip('Sort the tags'), findsNothing);
      expect(find.text('New tag'), findsNothing);
      expect(find.text('New group'), findsNothing);
    });

    testWidgets('sorts its tags, and remembers how', (tester) async {
      final flat = Category(
          id: 2,
          category: 'Persons',
          color: '#60ccff',
          isLocked: false,
          kind: CategoryKind.person,
          tags: persons.tags);
      whenListen(homeCubit, states.stream,
          initialState: state.copyWith(categories: [dates, flat]));
      await openPage(tester, 'Persons');
      expect(chips(tester), ['Carol', 'Alice', 'Bob']);

      await tester.tap(find.byTooltip('Sort the tags'));
      await tester.pumpAndSettle();
      await tester
          .tap(find.widgetWithText(CheckedPopupMenuItem<TagSort>, 'A to Z'));
      await tester.pumpAndSettle();

      expect(chips(tester), ['Alice', 'Bob', 'Carol']);
      expect(await loadTagSort(), TagSort.name);
    });

    testWidgets('finds a tag, in a folded section too', (tester) async {
      await openPage(tester, 'Persons');
      await tester.tap(find.text('Family'));
      await tester.pumpAndSettle();
      expect(chips(tester), ['Carol']);

      await tester.enterText(find.byType(TextField), 'ali');
      await tester.pumpAndSettle();
      expect(chips(tester), ['Alice']);
      // Nothing in it: the section leaves with its heading.
      expect(find.text('No group'), findsNothing);
    });

    testWidgets('keeps what is typed when the field scrolls away',
        (tester) async {
      final crowd = Category(
          id: 2,
          category: 'Persons',
          color: '#60ccff',
          isLocked: false,
          kind: CategoryKind.person,
          tags: [
            for (var i = 0; i < 400; i++)
              Tag(id: 100 + i, tag: 'Person $i', idCategory: 2)
          ],
          groups: [
            for (var i = 0; i < 8; i++)
              TagGroup(
                  id: i,
                  name: 'Group $i',
                  members: [for (var j = 0; j < 50; j++) 100 + i * 50 + j])
          ]);
      whenListen(homeCubit, states.stream,
          initialState: state.copyWith(categories: [dates, crowd]));
      await openPage(tester, 'Persons');
      await tester.enterText(find.byType(TextField), 'person');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      final scrollable = find.byType(CustomScrollView);
      await tester.drag(scrollable, const Offset(0, -6000));
      await tester.pumpAndSettle();
      await tester.drag(scrollable, const Offset(0, 6000));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextField, 'person'), findsOneWidget);
    });

    testWidgets('closes with its dialogs once the category is gone',
        (tester) async {
      await openPage(tester, 'Persons');
      await tester.tap(find.text('New tag'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      states.add(state.copyWith(categories: [dates, hobbies, others]));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(CategoryPage), findsNothing);
      expect(find.text('Hobbies'), findsOneWidget);
    });

    testWidgets('follows a category created offline once it is sent',
        (tester) async {
      Category trips(int id) => Category(
          id: id,
          category: 'Trips',
          color: '#60ccff',
          isLocked: false,
          kind: CategoryKind.custom,
          tags: [Tag(id: id * 10, tag: 'Rome', idCategory: id)]);
      whenListen(homeCubit, states.stream,
          initialState: state.copyWith(categories: [dates, trips(-3)]));
      await openPage(tester, 'Trips');

      states.add(state.copyWith(categories: [dates, trips(9)]));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPage), findsOneWidget);
      expect(chips(tester), ['Rome']);

      // Followed by its new id from then on.
      states.add(state.copyWith(categories: [dates]));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPage), findsNothing);
    });
  });

  testWidgets('the events of a category show in the Search tab',
      (tester) async {
    final eventsRepository = MockEventsRepository();
    final listCubit = ListCubit(homeCubit)..addTypedTerm('Football');
    final insertCubit = InsertCubit(eventsRepository, MockTagsRepository());
    addTearDown(listCubit.close);
    addTearDown(insertCubit.close);

    final settingsRepository = MockSettingsRepository();
    when(() => settingsRepository.getServerVersion())
        .thenAnswer((_) async => null);

    await tester.pumpWidget(MultiBlocProvider(
      providers: [
        RepositoryProvider<SettingsRepository>.value(value: settingsRepository),
        BlocProvider<ListCubit>.value(value: listCubit),
        BlocProvider<InsertCubit>.value(value: insertCubit),
      ],
      child: app(const HomeView(false)),
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find
        .descendant(
            of: find.byType(BottomNavigationBar), matching: find.byType(FaIcon))
        .first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Persons'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show the 3 events'));
    await tester.pumpAndSettle();

    expect(find.byType(CategoriesPage), findsNothing);
    expect(find.widgetWithText(AppBar, 'Search'), findsOneWidget);
    // In place of the search that was there.
    expect(
        listCubit.state.terms, [const SearchTerm('Persons', category: true)]);
    expect(listCubit.state.events, hasLength(3));
  });
}
