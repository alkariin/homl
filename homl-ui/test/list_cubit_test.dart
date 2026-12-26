import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/data/models/tag_group.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/list/bloc/list_cubit.dart';

class MockHomeCubit extends MockCubit<HomeState> implements HomeCubit {}

Tag tag(int id, String name, {int? parent}) =>
    Tag(id: id, tag: name, idCategory: 1, idParentTag: parent);

Event event(int id, List<Tag> tags) => Event(
    id: id,
    description: 'event $id',
    date: DateTime(2026),
    isOngoing: false,
    tags: tags);

void main() {
  final categories = [
    Category(id: 1, category: 'Others', color: '#fff', isLocked: true, tags: [
      tag(1, 'Football'),
      tag(2, 'Foot', parent: 1),
      tag(3, 'Movie Night'),
    ]),
  ];
  final football = event(1, [tag(1, 'Football')]);
  final foot = event(2, [tag(2, 'Foot', parent: 1)]);
  final movie = event(3, [tag(3, 'Movie Night')]);

  HomeState loadedState() => HomeState.initial('user').copyWith(
      events: [football, foot, movie],
      categories: categories,
      initialized: true);

  late MockHomeCubit homeCubit;

  test('stays loading until the shared events are initialized', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: HomeState.initial('user'));

    final cubit = ListCubit(homeCubit);

    expect(cubit.state.loading, isTrue);
    expect(cubit.state.events, isEmpty);
  });

  test('serves every event once the home state is loaded', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());

    final cubit = ListCubit(homeCubit);

    expect(cubit.state.loading, isFalse);
    expect(cubit.state.events, [football, foot, movie]);
  });

  test('filters locally, case-insensitively and through synonyms', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());

    final cubit = ListCubit(homeCubit);
    cubit.addTypedTerm('  foot ');

    // The synonym group matches, and the mark gets the stored casing.
    expect(cubit.state.terms, [const SearchTerm('foot')]);
    expect(cubit.state.chosenTagNames(homeCubit.state.categories), ['Foot']);
    expect(cubit.state.events, [football, foot]);

    cubit.removeTerm(const SearchTerm('foot'));
    expect(cubit.state.terms, isEmpty);
    expect(cubit.state.isSearching, isFalse);
    expect(cubit.state.events, [football, foot, movie]);
  });

  test('ignores duplicated filters whatever their casing', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());

    final cubit = ListCubit(homeCubit);
    cubit.addTypedTerm('movie night');
    cubit.addTypedTerm('MOVIE NIGHT');
    cubit.addTag('Movie Night');

    expect(cubit.state.terms, [const SearchTerm('movie night')]);
    expect(cubit.state.events, [movie]);
  });

  test('the same term the other way round turns over in place', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());

    final cubit = ListCubit(homeCubit);
    cubit.addTypedTerm('Movie Night');
    cubit.addTypedTerm('Foot');
    cubit.addTypedTerm('-movie night');

    expect(cubit.state.terms, [
      const SearchTerm('movie night', exclude: true),
      const SearchTerm('Foot'),
    ]);
    expect(cubit.state.events, [football, foot]);
    // An excluded tag is no tag the mark wears.
    expect(cubit.state.chosenTagNames(homeCubit.state.categories), ['Foot']);

    // A tag picked in the sheet asks for it again.
    cubit.addTag('Movie Night');
    expect(cubit.state.terms.first, const SearchTerm('Movie Night'));
    expect(cubit.state.events, isEmpty);
  });

  test('a quoted term stays apart from the tag of the same name', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());

    final cubit = ListCubit(homeCubit);
    cubit.addTypedTerm('Football');
    cubit.addTypedTerm('"football"');

    expect(cubit.state.terms, hasLength(2));
    expect(
        cubit.state.chosenTagNames(homeCubit.state.categories), ['Football']);
  });

  test('a picked tag is taken as it is named', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());

    final cubit = ListCubit(homeCubit);
    cubit.addTag('-Odd');
    cubit.addTypedTerm('  ');
    cubit.addTypedTerm('-');

    expect(cubit.state.terms, [const SearchTerm('-Odd')]);
  });

  test('a group is one filter, one of its tags then all of them', () {
    final grouped = [
      Category(id: 1, category: 'Others', color: '#fff', isLocked: true, tags: [
        tag(1, 'Football'),
        tag(2, 'Foot', parent: 1),
        tag(3, 'Movie Night'),
      ], groups: [
        TagGroup(id: 5, name: 'Weekend', members: [1, 3])
      ]),
    ];
    final both = event(4, [tag(2, 'Foot', parent: 1), tag(3, 'Movie Night')]);
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState()
            .copyWith(events: [football, movie, both], categories: grouped));

    final cubit = ListCubit(homeCubit);
    cubit.addGroup('weekend');

    expect(cubit.state.terms, [const SearchTerm('weekend', group: true)]);
    expect(cubit.state.events, [football, movie, both]);
    // The mark wears the group's first tag.
    expect(cubit.state.chosenTagNames(grouped), ['Football']);

    cubit.toggleGroupAll(cubit.state.terms.single);
    expect(cubit.state.terms.single.all, isTrue);
    expect(cubit.state.events, [both]);

    // Picked again behind a '-', it turns over in place.
    cubit.addGroup('-Weekend');
    expect(cubit.state.terms,
        [const SearchTerm('Weekend', group: true, exclude: true)]);
    expect(cubit.state.events, isEmpty);
    expect(cubit.state.chosenTagNames(grouped), isEmpty);
  });

  test('a whole category is one filter, turned over by a -', () {
    final sorted = [
      Category(id: 1, category: 'Others', color: '#fff', isLocked: true, tags: [
        tag(1, 'Football'),
      ]),
      Category(
          id: 2,
          category: 'Going Out',
          color: '#eee',
          isLocked: false,
          tags: [tag(3, 'Movie Night')]),
    ];
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState()
            .copyWith(events: [football, movie], categories: sorted));

    final cubit = ListCubit(homeCubit);
    cubit.addCategory('Going Out');

    expect(cubit.state.terms, [const SearchTerm('Going Out', category: true)]);
    expect(cubit.state.events, [movie]);
    // The mark wears the category's first tag.
    expect(cubit.state.chosenTagNames(sorted), ['Movie Night']);

    cubit.addCategory('-Going Out');
    expect(cubit.state.terms,
        [const SearchTerm('Going Out', category: true, exclude: true)]);
    expect(cubit.state.events, [football]);
    expect(cubit.state.chosenTagNames(sorted), isEmpty);
  });

  test('showing a category replaces the search, in the list', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());

    final cubit = ListCubit(homeCubit)
      ..addTypedTerm('Movie Night')
      ..setRange(DayRange(DateTime(2020), DateTime(2021)))
      ..toggleTimeline();
    cubit.showCategory(categories.first);

    expect(cubit.state.terms, [const SearchTerm('Others', category: true)]);
    expect(cubit.state.range, isNull);
    expect(cubit.state.timeline, isFalse);
    expect(cubit.state.events, hasLength(3));
  });

  test('a range narrows the search, a new one replaces it', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState().copyWith(events: [
          football,
          Event(
              id: 4,
              description: 'still at it',
              date: DateTime(2020, 3, 1),
              isOngoing: true,
              tags: const []),
        ]));

    final cubit = ListCubit(homeCubit, now: () => DateTime(2026, 10, 17));
    cubit.setRange(DayRange(DateTime(2025, 1, 1), DateTime(2025, 12, 31)));
    expect(cubit.state.isSearching, isTrue);
    expect(cubit.state.events.map((e) => e.id), [4]);

    cubit.setRange(DayRange(DateTime(2026, 1, 1), DateTime(2026, 1, 1)));
    expect(cubit.state.range,
        DayRange(DateTime(2026, 1, 1), DateTime(2026, 1, 1)));
    expect(cubit.state.events.map((e) => e.id), [1, 4]);

    cubit.setRange(null);
    expect(cubit.state.isSearching, isFalse);
  });

  test('the timeline keeps the search, and a refresh keeps the timeline',
      () async {
    homeCubit = MockHomeCubit();
    final controller = StreamController<HomeState>();
    whenListen(homeCubit, controller.stream, initialState: loadedState());

    final cubit = ListCubit(homeCubit);
    cubit.addTypedTerm('foot');
    cubit.toggleTimeline();

    expect(cubit.state.timeline, isTrue);
    expect(cubit.state.terms, [const SearchTerm('foot')]);
    expect(cubit.state.events, [football, foot]);

    // A refresh bringing one more match (an identical state is not
    // emitted again).
    final another = event(4, [tag(2, 'Foot', parent: 1)]);
    controller
        .add(loadedState().copyWith(events: [football, foot, movie, another]));
    await expectLater(
        cubit.stream,
        emitsThrough(
            predicate<ListState>((s) => s.timeline && s.events.length == 3)));

    cubit.toggleTimeline();
    expect(cubit.state.timeline, isFalse);

    await cubit.close();
    await controller.close();
  });

  test('a folded month stays folded through a search and a view switch', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());
    final cubit = ListCubit(homeCubit);
    final october = DateTime(2026, 10);

    cubit.toggleMonth(october);
    expect(cubit.state.collapsed, {october});

    cubit.addTypedTerm('foot');
    cubit.toggleTimeline();
    cubit.toggleTimeline();
    expect(cubit.state.collapsed, {october});

    cubit.toggleMonth(october);
    expect(cubit.state.collapsed, isEmpty);
  });

  test('a category unfolds in the timeline, a searched one by itself', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());
    final cubit = ListCubit(homeCubit);

    cubit.addCategory('-Others');
    expect(cubit.state.expanded, isEmpty);
    cubit.addCategory('Others');
    expect(cubit.state.expanded, {1});

    // Kept through a view switch and a search.
    cubit.toggleTimeline();
    cubit.addTypedTerm('foot');
    expect(cubit.state.expanded, {1});
    cubit.toggleCategory(1);
    expect(cubit.state.expanded, isEmpty);
  });

  test('something picked in the timeline adds to the search, in the list', () {
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: loadedState());
    final cubit = ListCubit(homeCubit)
      ..addCategory('Others')
      ..toggleTimeline();
    final year = DayRange(DateTime(2026), DateTime(2026, 12, 31));

    cubit.showPicked(const SearchTerm('Football'), year);
    expect(cubit.state.timeline, isFalse);
    expect(cubit.state.terms, [
      const SearchTerm('Others', category: true),
      const SearchTerm('Football'),
    ]);
    expect(cubit.state.range, year);
    expect(cubit.state.events, [football, foot]);

    // Without days of its own, it keeps those of the search.
    cubit.showPicked(const SearchTerm('Football'), null);
    expect(cubit.state.terms, hasLength(2));
    expect(cubit.state.range, year);
  });

  test('re-applies the filters when the shared events change', () async {
    homeCubit = MockHomeCubit();
    final controller = StreamController<HomeState>();
    whenListen(homeCubit, controller.stream,
        initialState: HomeState.initial('user'));

    final cubit = ListCubit(homeCubit);
    // Set before the categories load: it becomes the tag once they do.
    cubit.addTypedTerm('football');
    expect(cubit.state.events, isEmpty);

    controller.add(loadedState());
    await expectLater(
      cubit.stream,
      emitsThrough(
          predicate<ListState>((s) => !s.loading && s.events.length == 2)),
    );

    await cubit.close();
    await controller.close();
  });
}
