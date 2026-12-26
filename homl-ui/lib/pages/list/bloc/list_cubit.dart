import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';

part 'list_state.dart';

/// Filters the events held by [HomeCubit] locally: the full list is already
/// in memory (and cached offline), so the search is instant and needs no
/// network round-trip.
class ListCubit extends Cubit<ListState> {
  final HomeCubit homeCubit;

  /// Today, for the open periods a range has to reach (tests pin it).
  final DateTime Function() _now;
  late final StreamSubscription<HomeState> _homeSubscription;

  ListCubit(this.homeCubit, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(ListState.initial()) {
    // Follow the shared events/categories: an insert or a lost/recovered
    // connection re-applies the current search automatically.
    _homeSubscription = homeCubit.stream.listen((_) {
      _search(state.terms, state.range);
    });

    _search(state.terms, state.range);
  }

  void _search(List<SearchTerm> terms, DayRange? range,
      {bool? timeline, Set<int>? expanded}) {
    final home = homeCubit.state;
    emit(ListState(
      terms: terms,
      range: range,
      events: searchEvents(home.events, home.categories,
          terms: terms, range: range, today: _now()),
      loading: !home.initialized,
      timeline: timeline ?? state.timeline,
      collapsed: state.collapsed,
      expanded: expanded ?? state.expanded,
    ));
  }

  /// A term typed in the field: a leading '-' excludes, quotes search the
  /// descriptions only (see [SearchTerm.parse]).
  void addTypedTerm(String typed) {
    final term = SearchTerm.parse(typed);
    if (term != null) _addTerm(term);
  }

  /// A tag picked in the tag sheet, taken as it is named.
  void addTag(String name) {
    final text = name.trim();
    if (text.isNotEmpty) _addTerm(SearchTerm(text));
  }

  /// A tag group picked in the field ("-Family" excludes it) or in the tag
  /// sheet: the events carrying at least one of its tags, until
  /// [toggleGroupAll] asks for all of them.
  void addGroup(String typed) {
    final term = SearchTerm.parse(typed);
    if (term != null && !term.quoted) _addTerm(term.asGroup());
  }

  /// A whole category picked in the field ("-Persons" excludes it) or in the
  /// tag sheet, by its stored name: the events carrying any of its tags. The
  /// timeline then shows them tag by tag.
  void addCategory(String typed) {
    final term = SearchTerm.parse(typed);
    if (term == null || term.quoted) return;
    final category = term.exclude
        ? null
        : categoriesNamed(homeCubit.state.categories, term.text).firstOrNull;
    _search(_with(term.asCategory()), state.range,
        expanded: {...state.expanded, if (category != null) category.id});
  }

  /// Searches [category] alone, in place of whatever was asked: "Show the 12
  /// events" on its page finds those twelve, in the list.
  void showCategory(Category category) =>
      _search([SearchTerm(category.category, category: true)], null,
          timeline: false);

  /// Something picked in the timeline: its events, in the list. [term] adds
  /// to the search, [range] (when the tap aimed at one) replaces its days.
  void showPicked(SearchTerm term, DayRange? range) =>
      _search(_with(term), range ?? state.range, timeline: false);

  /// Switches a group term between one of its tags and all of them.
  void toggleGroupAll(SearchTerm term) {
    final index = state.terms.indexOf(term);
    if (index == -1 || !term.group) return;
    _search([...state.terms]..[index] = term.toggledAll(), state.range);
  }

  void _addTerm(SearchTerm term) => _search(_with(term), state.range);

  /// The terms with [term], unless it is there already. The same term the
  /// other way round ("-Bob" while "Bob" is set) turns over in place, since
  /// asking for both could only ever find nothing.
  List<SearchTerm> _with(SearchTerm term) {
    final index = state.terms.indexWhere(term.sameAs);
    if (index == -1) return [...state.terms, term];
    if (state.terms[index].exclude == term.exclude) return state.terms;
    return [...state.terms]..[index] = term;
  }

  void removeTerm(SearchTerm term) {
    _search(state.terms.where((t) => t != term).toList(), state.range);
  }

  /// Narrows the search to [range], replacing the one set before; null lifts
  /// it.
  void setRange(DayRange? range) => _search(state.terms, range);

  void _show({bool? timeline, Set<DateTime>? collapsed, Set<int>? expanded}) =>
      emit(ListState(
        terms: state.terms,
        range: state.range,
        events: state.events,
        loading: state.loading,
        timeline: timeline ?? state.timeline,
        collapsed: collapsed ?? state.collapsed,
        expanded: expanded ?? state.expanded,
      ));

  static Set<T> _toggled<T>(Set<T> set, T value) =>
      set.contains(value) ? ({...set}..remove(value)) : {...set, value};

  /// Switches between the event list and the timeline. The search stays as
  /// it is: both views show the same results.
  void toggleTimeline() => _show(timeline: !state.timeline);

  /// Folds [month] (its first day) in the list, or unfolds it.
  void toggleMonth(DateTime month) =>
      _show(collapsed: _toggled(state.collapsed, month));

  /// Unfolds the category of [id] into its tags in the timeline, or folds it.
  void toggleCategory(int id) => _show(expanded: _toggled(state.expanded, id));

  @override
  Future<void> close() {
    _homeSubscription.cancel();
    return super.close();
  }
}
