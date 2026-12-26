part of 'list_cubit.dart';

class ListState extends Equatable {
  /// Terms typed or picked in the search field, in the order they were added
  /// (AND semantics, see [searchEvents]).
  final List<SearchTerm> terms;

  /// Days picked to narrow the search; null when none are.
  final DayRange? range;

  final List<Event> events;

  /// True until the shared events were loaded at least once (cache or
  /// network); the filtering itself is synchronous.
  final bool loading;

  /// The results are shown as a timeline by category and tag rather than the
  /// list of events (the switch above them).
  final bool timeline;

  /// The months folded in the list (a tap on their heading): their events
  /// are hidden, the heading and its count stay. Each one is the first day
  /// of its month. Kept through the searches and the view switches, for as
  /// long as the home page lives.
  final Set<DateTime> collapsed;

  /// The categories unfolded into their tags in the timeline, by id. Kept
  /// the same way.
  final Set<int> expanded;

  const ListState(
      {required this.terms,
      this.range,
      required this.events,
      required this.loading,
      this.timeline = false,
      this.collapsed = const {},
      this.expanded = const {}});

  ListState.initial() : this(terms: [], events: [], loading: true);

  /// A term or a range narrows the list.
  bool get isSearching => terms.isNotEmpty || range != null;

  /// The tags the search asks for, in the stored casing: what the app bar
  /// mark follows. An excluded or quoted term is no tag to wear; a term
  /// naming no tag falls through the mark's own lookup. A group, or a whole
  /// category, stands for its first tag, which wears its color, as in the
  /// field.
  List<String> chosenTagNames(List<Category> categories) => [
        for (final term in terms)
          if (term.exclude)
            ...const <String>[]
          else if (term.group &&
              groupMemberNames(categories, term.text).isNotEmpty)
            groupMemberNames(categories, term.text).first
          else if (term.category &&
              categoryMemberNames(categories, term.text).isNotEmpty)
            categoryMemberNames(categories, term.text).first
          else if (term.tagName != null)
            term.tagName!,
      ];

  @override
  List<Object?> get props =>
      [terms, range, events, loading, timeline, collapsed, expanded];
}
