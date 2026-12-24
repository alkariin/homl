import 'package:equatable/equatable.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/helpers/event_period.dart';

final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Mirrors the backend tag normalization (application.titleCase): the first
/// letter of every word is upper-cased and the rest lower-cased, a word
/// starting after any non-letter/non-digit rune ("MOVIE night" -> "Movie
/// Night", "jean-PIERRE" -> "Jean-Pierre"). Tags are stored in this canonical
/// form, so local matching must normalize the exact same way.
String normalizeTagName(String name) {
  final buffer = StringBuffer();
  var prevIsWordChar = false;
  for (final rune in name.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(prevIsWordChar ? char.toLowerCase() : char.toUpperCase());
    prevIsWordChar = _wordChar.hasMatch(char);
  }
  return buffer.toString();
}

/// A term typed in the Search tab field. It stands for a tag when one bears
/// its name (a synonym included), and is otherwise looked up in the
/// descriptions. That is settled at search time, never when the term is
/// typed: a term set before the categories load, or before its tag exists,
/// still finds what it names. A [group] term stands for the tag group of
/// that name instead, a [category] term for the whole category.
class SearchTerm extends Equatable {
  /// What was typed, without its leading '-' and its quotes.
  final String text;

  /// Typed with a leading '-': the events it matches are left out.
  final bool exclude;

  /// Typed in quotes: always looked up in the descriptions, even when a tag
  /// bears the name.
  final bool quoted;

  /// Picked as a tag group (a suggestion, the picker, its name typed in
  /// full): the events carrying at least one of its tags, or all of them
  /// with [all]. Excluded, the events carrying none of them.
  final bool group;

  /// A [group] term asking for every tag of the group, not just one.
  final bool all;

  /// Picked as a whole category, by its stored name (a suggestion, the
  /// picker, its name typed in full): the events carrying at least one of
  /// its tags. Excluded, the events carrying none of them. Never set along
  /// with [group].
  final bool category;

  const SearchTerm(this.text,
      {this.exclude = false,
      this.quoted = false,
      this.group = false,
      this.all = false,
      this.category = false});

  /// This term as the group of its name, asking for one of its tags.
  SearchTerm asGroup() => SearchTerm(text, exclude: exclude, group: true);

  /// This term as the category of its name.
  SearchTerm asCategory() => SearchTerm(text, exclude: exclude, category: true);

  /// This group term asking for all its tags, or back to one of them.
  SearchTerm toggledAll() =>
      SearchTerm(text, exclude: exclude, group: group, all: !all);

  /// Reads a typed term: `-Bob` excludes, `"Paris"` searches the
  /// descriptions only, `-"Paris"` does both. The closing quote may be left
  /// out, and the typographic quotes a phone keyboard puts in work too. Null
  /// when nothing is left to search.
  static SearchTerm? parse(String typed) {
    var text = typed.trim().replaceAll(_spaces, ' ');
    var exclude = false;
    if (text.startsWith('-')) {
      exclude = true;
      text = text.substring(1).trim();
    }

    var quoted = false;
    if (text.isNotEmpty && _openingQuotes.contains(text[0])) {
      quoted = true;
      text = text.substring(1);
      if (text.isNotEmpty && _closingQuotes.contains(text[text.length - 1])) {
        text = text.substring(0, text.length - 1);
      }
      text = text.trim();
    }

    if (text.isEmpty) return null;
    return SearchTerm(text, exclude: exclude, quoted: quoted);
  }

  /// Name of the tag the term stands for when one bears it, in the stored
  /// casing (for a [group] or [category] term, once none bears its name
  /// anymore); null for a quoted term, which is never a tag.
  String? get tagName => quoted ? null : normalizeTagName(text);

  /// The term as typed: what its chip is called, and how the field tells it
  /// is already chipped.
  String get typed => '${exclude ? '-' : ''}${quoted ? '"$text"' : text}';

  /// Same search, whether it includes or excludes.
  bool sameAs(SearchTerm other) =>
      other.quoted == quoted &&
      other.group == group &&
      other.category == category &&
      other.text.toLowerCase() == text.toLowerCase();

  @override
  List<Object?> get props => [text, exclude, quoted, group, all, category];
}

/// An inclusive span of calendar days narrowing a search.
class DayRange extends Equatable {
  final DateTime first;
  final DateTime last;

  DayRange(DateTime first, DateTime last)
      : first = dayOf(first),
        last = dayOf(last);

  /// Whether [event] took place on one of the days at least. An open period
  /// runs until [today].
  bool overlaps(Event event, DateTime today) {
    final start = dayOf(event.date);
    var end = dayOf(event.endDate ?? event.date);
    if (event.isOngoing) {
      final now = dayOf(today);
      if (now.isAfter(end)) end = now;
    }
    return !start.isAfter(last) && !end.isBefore(first);
  }

  @override
  List<Object?> get props => [first, last];
}

/// The Search tab, run on the local data: the events matching every term and
/// taking place in [range].
///
/// A term naming a tag matches the way the backend search does
/// (FindEventsWithTags): through its whole synonym group (group root =
/// idParentTag ?? id), and through every homonym's group when several
/// categories have a tag of that name. Any other term is looked up in the
/// descriptions (see [foldForSearch]). A [SearchTerm.group] term matches an
/// event carrying one of the group's tags (through their synonyms too), or
/// every one of them with [SearchTerm.all]; a [SearchTerm.category] term
/// matches one carrying any tag of the category. One naming no group or
/// category anymore falls back to the rules above. A term with
/// [SearchTerm.exclude] keeps the events it does not match.
List<Event> searchEvents(List<Event> events, List<Category> categories,
    {List<SearchTerm> terms = const [],
    DayRange? range,
    required DateTime today}) {
  if (terms.isEmpty && range == null) {
    return events;
  }

  // Tag name -> synonym-group roots of every tag carrying that name.
  final groupsByName = <String, Set<int>>{};
  for (final category in categories) {
    for (final tag in category.tags) {
      groupsByName
          .putIfAbsent(tag.tag, () => {})
          .add(tag.idParentTag ?? tag.id);
    }
  }

  // Folded once per event, however many text terms there are.
  final folded = Map<Event, String>.identity();
  String descriptionOf(Event event) =>
      folded.putIfAbsent(event, () => foldForSearch(event.description));

  bool hasRoot(Event event, int root) =>
      event.tags.any((tag) => (tag.idParentTag ?? tag.id) == root);

  final matchers = terms.map((term) {
    final groups = groupsByName[term.tagName];
    final members = term.group
        ? groupMemberIds(categories, term.text)
        : term.category
            ? categoryMemberIds(categories, term.text)
            : null;
    final bool Function(Event) matches;
    if (members != null) {
      // Members are main tags: their id is the root of their synonyms.
      matches = term.all && !term.exclude
          ? (event) =>
              members.isNotEmpty &&
              members.every((root) => hasRoot(event, root))
          : (event) => event.tags
              .any((tag) => members.contains(tag.idParentTag ?? tag.id));
    } else if (groups != null) {
      matches = (event) =>
          event.tags.any((tag) => groups.contains(tag.idParentTag ?? tag.id));
    } else {
      final needle = foldForSearch(term.text);
      matches = (event) => descriptionOf(event).contains(needle);
    }
    return term.exclude ? (Event event) => !matches(event) : matches;
  }).toList();

  return events
      .where((event) =>
          (range == null || range.overlaps(event, today)) &&
          matchers.every((matches) => matches(event)))
      .toList();
}

/// The tags held by the tag groups named [name] (as a tag name compares,
/// see [normalizeTagName]), every category together; null when no group
/// bears it. Ids of main tags, a member deleted meanwhile left out.
Set<int>? groupMemberIds(List<Category> categories, String name) {
  final wanted = normalizeTagName(name.trim());
  Set<int>? members;
  for (final category in categories) {
    final tagIds = {
      for (final tag in category.tags)
        if (tag.idParentTag == null) tag.id
    };
    for (final group in category.groups) {
      if (normalizeTagName(group.name) != wanted) continue;
      (members ??= {}).addAll(group.members.where(tagIds.contains));
    }
  }
  return members;
}

/// The categories named [name], compared like a tag name (see
/// [normalizeTagName]): one, unless two bear the same name.
Iterable<Category> categoriesNamed(List<Category> categories, String name) {
  final wanted = normalizeTagName(name.trim());
  return categories
      .where((category) => normalizeTagName(category.category) == wanted);
}

/// The tags of the categories named [name]; null when none bears it. Ids of
/// main tags: their synonyms match through them.
Set<int>? categoryMemberIds(List<Category> categories, String name) {
  final named = categoriesNamed(categories, name);
  if (named.isEmpty) return null;
  return {
    for (final category in named)
      for (final tag in category.tags)
        if (tag.idParentTag == null) tag.id
  };
}

/// [text] as the description search compares it: lower-cased, the accents
/// of the Latin letters dropped, curly apostrophes made straight and any run
/// of spaces made one, so "Ete", "l'ete" or two spaces typed by mistake still
/// find what was written with accents, a phone apostrophe or a line break.
String foldForSearch(String text) {
  final buffer = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    buffer.write(_folds[rune] ?? String.fromCharCode(rune));
  }
  return buffer.toString().replaceAll(_spaces, ' ');
}

final _spaces = RegExp(r'\s+');

/// Straight and typographic quotes (English, French and German keyboards).
const _openingQuotes = '"\u201c\u201e\u00ab';
const _closingQuotes = '"\u201d\u201c\u00bb';

/// Lower-case accented letters (escaped, so the source stays ASCII) and what
/// they fold to.
const _accents = {
  'a': '\u00e0\u00e1\u00e2\u00e3\u00e4\u00e5',
  'ae': '\u00e6',
  'c': '\u00e7',
  'e': '\u00e8\u00e9\u00ea\u00eb',
  'i': '\u00ec\u00ed\u00ee\u00ef',
  'n': '\u00f1',
  'o': '\u00f2\u00f3\u00f4\u00f5\u00f6\u00f8',
  'oe': '\u0153',
  'ss': '\u00df',
  'u': '\u00f9\u00fa\u00fb\u00fc',
  'y': '\u00fd\u00ff',
  "'": '\u2019\u02bc',
};

final _folds = {
  for (final entry in _accents.entries)
    for (final rune in entry.value.runes) rune: entry.key,
};

/// Stored names of the tags [groupMemberIds] finds, in their categories'
/// order: what a group term's chip lists, and the first one the app bar
/// mark wears.
List<String> groupMemberNames(List<Category> categories, String name) =>
    _namesOf(categories, groupMemberIds(categories, name));

/// Stored names of the tags [categoryMemberIds] finds, in their order.
List<String> categoryMemberNames(List<Category> categories, String name) =>
    _namesOf(categories, categoryMemberIds(categories, name));

List<String> _namesOf(List<Category> categories, Set<int>? ids) => [
      if (ids != null)
        for (final category in categories)
          for (final tag in category.tags)
            if (ids.contains(tag.id)) tag.tag
    ];
