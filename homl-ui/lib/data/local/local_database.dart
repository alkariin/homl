import 'package:homl/helpers/date_tags.dart';
import 'package:homl/helpers/event_search.dart' show normalizeTagName;

/// A write the database turns down, answered as the server's error envelope
/// (homl-web/docs/api.md, "Conventions"): the repositories tell the cases
/// apart exactly as they do for the server's.
class LocalRefusal implements Exception {
  final int status;
  final String type;
  final String? code;
  final String message;

  const LocalRefusal(this.status, this.type, this.message, {this.code});

  const LocalRefusal.badRequest(String message)
      : this(400, 'BAD_REQUEST', message);

  const LocalRefusal.forbidden() : this(403, 'FORBIDDEN', 'Forbidden');

  const LocalRefusal.notFound(String what)
      : this(404, 'NOT_FOUND', '$what not found');

  const LocalRefusal.nameConflict(String message)
      : this(409, 'CONFLICT', message, code: 'TAG_NAME_CONFLICT');

  Map<String, dynamic> toJson() => {
        'error': {
          'type': type,
          if (code != null) 'code': code,
          'message': message,
        },
      };

  @override
  String toString() => 'LocalRefusal($status, $message)';
}

/// The account of the no-server mode (homl-web/docs/local-mode.md): the
/// categories, tags, tag groups, events and settings of the one user of
/// this device, with the rules the Go backend applies to a plain (not
/// end-to-end encrypted) account — title-cased names, the reserved date
/// names, unique names per category, synonyms one level deep, the date tags
/// derived from the periods, what a deletion takes along. Each method is one
/// route of the API, taking its JSON body and answering what the server
/// would; a refusal is a [LocalRefusal].
///
/// Pure and in memory: [LocalServer] persists it and puts a refused write
/// back as it was, so a method may give up halfway.
class LocalDatabase {
  LocalDatabase._(this._generation, this._nextId, this._revision,
      this._settings, this._categories, this._tags, this._groups, this._events);

  /// A fresh account: the three categories the server seeds at registration
  /// (homl-web/docs/default-categories.md), in English like there.
  factory LocalDatabase.seeded(
      {required String language, required String generation}) {
    final database = LocalDatabase._(generation, 1, 0,
        {'language': language, 'defaultScreen': false}, [], [], [], []);
    for (final (name, color, kind, locked) in _defaultCategories) {
      database._categories.add(_Category(
          id: database._newId(),
          name: name,
          color: color,
          isLocked: locked,
          kind: kind));
    }
    return database;
  }

  static const _defaultCategories = [
    ('Dates', '#ffff60', 'date', true),
    ('Persons', '#60ccff', 'person', false),
    ('Others', '#999999', 'other', true),
  ];

  static const formatVersion = 1;

  /// Reads back what [toJson] wrote. Throws a [FormatException] for anything
  /// else, a newer format included.
  factory LocalDatabase.fromJson(Map<String, dynamic> json) {
    if (json['v'] != formatVersion) {
      throw FormatException('Unknown local data version ${json['v']}');
    }
    try {
      return LocalDatabase._(
        json['generation'] as String,
        json['nextId'] as int,
        json['revision'] as int,
        Map<String, dynamic>.from(json['settings'] as Map),
        [for (final c in json['categories'] as List) _Category.fromJson(c)],
        [for (final t in json['tags'] as List) _Tag.fromJson(t)],
        [for (final g in json['groups'] as List) _Group.fromJson(g)],
        [for (final e in json['events'] as List) _Event.fromJson(e)],
      );
    } on TypeError catch (error) {
      throw FormatException('Unreadable local data: $error');
    }
  }

  /// A copy: nothing in it is shared with the live database, so it can be
  /// kept to put a refused write back.
  Map<String, dynamic> toJson() => {
        'v': formatVersion,
        'generation': _generation,
        'nextId': _nextId,
        'revision': _revision,
        'settings': {..._settings},
        'categories': [for (final c in _categories) c.toJson()],
        'tags': [for (final t in _tags) t.toJson()],
        'groups': [for (final g in _groups) g.toJson()],
        'events': [for (final e in _events) e.toJson()],
      };

  /// Stands for the server's `dataGeneration`: fixed for the life of the
  /// data on this device.
  final String _generation;
  int _nextId;
  int _revision;
  final Map<String, dynamic> _settings;
  final List<_Category> _categories;
  final List<_Tag> _tags;
  final List<_Group> _groups;
  final List<_Event> _events;

  /// The fingerprint of everything [categories] and [events] answer: a new
  /// one after every write ([touch]), so the conditional reads of the
  /// repositories work as against the server.
  String get etag => '"$_generation-$_revision"';

  /// Counts a write: the next reads answer with a new [etag].
  void touch() => _revision++;

  int get eventCount => _events.length;

  int _newId() => _nextId++;

  // ---------------------------------------------------------------- reads

  /// `GET /settings`.
  Map<String, dynamic> settings() => {
        'language': _settings['language'],
        'defaultScreen': _settings['defaultScreen'] == true,
        'isE2eeEnabled': false,
        'dataGeneration': _generation,
      };

  /// `GET /categories`: by creation, each with its tags and groups.
  List<Map<String, dynamic>> categories() => [
        for (final category in _categories)
          {
            'id': category.id,
            'category': category.name,
            'color': category.color,
            'isLocked': category.isLocked,
            'kind': category.kind,
            'tags': [
              for (final tag in _tags)
                if (tag.idCategory == category.id) tag.toWire(),
            ],
            'groups': [
              for (final group in _groups)
                if (group.idCategory == category.id)
                  {
                    'id': group.id,
                    'name': group.name,
                    'members': [...group.members],
                  },
            ],
          },
      ];

  /// `GET /events`: latest day first, latest created first on the same day.
  List<Map<String, dynamic>> events() {
    final tagsById = {for (final tag in _tags) tag.id: tag};
    final sorted = [..._events]..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.id.compareTo(a.id);
      });
    return [
      for (final event in sorted)
        {
          'id': event.id,
          'description': event.description,
          'date': event.date,
          'endDate': event.endDate,
          'isOngoing': event.isOngoing,
          'tags': [
            for (final id in event.tags)
              if (tagsById[id] != null) tagsById[id]!.toWire(),
          ],
        },
    ];
  }

  /// `GET /tags/:id/usage`: the events carrying the tag's synonym group, and
  /// those carrying nothing else but date tags.
  Map<String, dynamic> tagUsage(int id) {
    final tag = _tag(id);
    if (tag == null) throw const LocalRefusal.badRequest('Unknown tag');
    final main = tag.idParentTag ?? tag.id;
    final group = {
      main,
      for (final other in _tags)
        if (other.idParentTag == main) other.id,
    };
    final (events, exclusive) = _usage(group);
    return {'events': events, 'exclusiveEvents': exclusive};
  }

  /// `GET /categories/:id/usage`.
  Map<String, dynamic> categoryUsage(int id) {
    if (_category(id) == null) throw const LocalRefusal.notFound('category');
    final tags = {
      for (final tag in _tags)
        if (tag.idCategory == id) tag.id,
    };
    final (events, exclusive) = _usage(tags);
    return {
      'tags': tags.length,
      'events': events,
      'exclusiveEvents': exclusive,
    };
  }

  (int, int) _usage(Set<int> tags) {
    final dates = _dateTagIds();
    var tagged = 0, exclusive = 0;
    for (final event in _events) {
      if (!event.tags.any(tags.contains)) continue;
      tagged++;
      if (!event.tags.any((id) => !tags.contains(id) && !dates.contains(id))) {
        exclusive++;
      }
    }
    return (tagged, exclusive);
  }

  // ------------------------------------------------------------- settings

  /// `PUT /settings`: the language and the home tab.
  Map<String, dynamic> putSettings(Map<String, dynamic> body) {
    final language = body['language'];
    final defaultScreen = body['defaultScreen'];
    if (language is! String || !const ['en', 'fr', 'de'].contains(language)) {
      throw const LocalRefusal.badRequest('The given language is not valid');
    }
    if (defaultScreen is! bool) {
      throw const LocalRefusal.badRequest(
          'The given defaultScreen is not valid');
    }
    _settings['language'] = language;
    _settings['defaultScreen'] = defaultScreen;
    return settings();
  }

  // ----------------------------------------------------------- categories

  /// `POST /categories`. [created] is false for a replay of an earlier
  /// create with the same `clientId`, which changes nothing.
  ({int id, bool created}) createCategory(Map<String, dynamic> body) {
    final clientId = body['clientId'];
    if (clientId is String) {
      for (final category in _categories) {
        if (category.clientId == clientId) {
          return (id: category.id, created: false);
        }
      }
    }
    final category = _Category(
        id: _newId(),
        name: _categoryName(body['category']),
        color: _color(body['color']),
        isLocked: false,
        kind: 'custom',
        clientId: clientId is String ? clientId : null);
    _categories.add(category);
    return (id: category.id, created: true);
  }

  /// `PATCH /categories/:id`: the name and the color.
  void updateCategory(int id, Map<String, dynamic> body) {
    final category = _category(id);
    if (category == null) throw const LocalRefusal.notFound('category');
    if (category.isLocked) throw const LocalRefusal.forbidden();
    category
      ..name = _categoryName(body['category'])
      ..color = _color(body['color']);
  }

  /// `DELETE /categories/:id`: `moveTags` hands the tags and groups to
  /// Others (refused when a name is taken there); otherwise the tags go,
  /// and `deleteEvents` takes every event carrying one of them along.
  void deleteCategory(int id, Map<String, dynamic> body) {
    final category = _category(id);
    if (category == null) throw const LocalRefusal.notFound('category');
    if (category.isLocked) throw const LocalRefusal.forbidden();

    final tags = [
      for (final tag in _tags)
        if (tag.idCategory == id) tag
    ];
    if (body['moveTags'] == true) {
      final others = _categoryOfKind('other');
      if (others == null) throw const LocalRefusal.badRequest('No Others');
      final taken = {
        for (final tag in _tags)
          if (tag.idCategory == others.id) tag.name,
      };
      if (tags.any((tag) => taken.contains(tag.name))) {
        throw const LocalRefusal.nameConflict(
            'A tag of this category already exists in the Other category');
      }
      final takenGroups = {
        for (final group in _groups)
          if (group.idCategory == others.id) group.name,
      };
      if (_groups.any((group) =>
          group.idCategory == id && takenGroups.contains(group.name))) {
        throw const LocalRefusal.nameConflict(
            'A tag group of this category already exists in the Other category');
      }
      for (final tag in tags) {
        tag.idCategory = others.id;
      }
      for (final group in _groups) {
        if (group.idCategory == id) group.idCategory = others.id;
      }
    } else {
      final ids = {for (final tag in tags) tag.id};
      if (body['deleteEvents'] == true) {
        _events.removeWhere((event) => event.tags.any(ids.contains));
      }
      for (final event in _events) {
        event.tags.removeWhere(ids.contains);
      }
      _tags.removeWhere((tag) => ids.contains(tag.id));
      _groups.removeWhere((group) => group.idCategory == id);
    }
    _categories.remove(category);
  }

  // ----------------------------------------------------------------- tags

  /// `POST /tags`: a main tag, or a synonym of one of the same category.
  int createTag(Map<String, dynamic> body) {
    final idCategory = _int(body['idCategory'], 'idCategory');
    final idParentTag = _optionalInt(body['idParentTag'], 'idParentTag');
    final name = _validateTag(body['tag'], idCategory, idParentTag);
    _checkFreeTagName(name, idCategory);
    final tag = _Tag(
        id: _newId(),
        name: name,
        idCategory: idCategory,
        idParentTag: idParentTag);
    _tags.add(tag);
    return tag.id;
  }

  /// `PATCH /tags/:id`, full state: a missing `idParentTag` makes it a main
  /// tag. A main tag moving takes its synonyms along; the groups follow
  /// (homl-web/docs/tag-groups.md, "Lifecycle").
  void updateTag(int id, Map<String, dynamic> body) {
    final tag = _tag(id);
    if (tag == null) throw const LocalRefusal.badRequest('Unknown tag');
    if (_category(tag.idCategory)?.kind == 'date') {
      throw const LocalRefusal.forbidden();
    }
    final idCategory = _int(body['idCategory'], 'idCategory');
    final idParentTag = _optionalInt(body['idParentTag'], 'idParentTag');
    final synonyms = [
      for (final other in _tags)
        if (other.idParentTag == id) other
    ];
    if (idParentTag != null && synonyms.isNotEmpty) {
      throw const LocalRefusal.badRequest(
          'A tag with synonyms cannot become a synonym');
    }
    if (idParentTag == id) {
      throw const LocalRefusal.badRequest('A tag cannot be its own synonym');
    }
    final name = _validateTag(body['tag'], idCategory, idParentTag);

    // What the target category holds besides this tag, and what arrives
    // with it: its synonyms when a main tag changes category.
    final staying = {
      for (final other in _tags)
        if (other.idCategory == idCategory && other.id != id) other.name,
    };
    final arriving = idParentTag == null && idCategory != tag.idCategory
        ? [for (final synonym in synonyms) synonym.name]
        : const <String>[];
    if (staying.contains(name) || arriving.contains(name)) {
      throw const LocalRefusal.nameConflict(
          'A tag with this name already exists in the target category');
    }
    if (arriving.any(staying.contains)) {
      throw const LocalRefusal.nameConflict(
          'A synonym of this tag already exists in the target category');
    }

    tag
      ..name = name
      ..idCategory = idCategory
      ..idParentTag = idParentTag;
    if (idParentTag == null) {
      for (final synonym in synonyms) {
        synonym.idCategory = idCategory;
      }
      // Leaving its category, it leaves that category's groups.
      for (final group in _groups) {
        if (group.idCategory != idCategory) group.members.remove(id);
      }
    } else {
      // Turned synonym: its main tag takes its place in the groups.
      for (final group in _groups) {
        if (!group.members.contains(id)) continue;
        if (group.idCategory == idCategory &&
            !group.members.contains(idParentTag)) {
          group.members[group.members.indexOf(id)] = idParentTag;
        } else {
          group.members.remove(id);
        }
      }
    }
  }

  /// `DELETE /tags/:id`: a synonym hands its events to its main tag; a main
  /// tag goes with its synonyms, and `deleteEvents` takes every event
  /// carrying one of them along. The groups lose it and stay, even empty.
  void deleteTag(int id, Map<String, dynamic>? body) {
    final tag = _tag(id);
    if (tag == null) throw const LocalRefusal.badRequest('Unknown tag');
    if (_category(tag.idCategory)?.kind == 'date') {
      throw const LocalRefusal.forbidden();
    }
    final parent = tag.idParentTag;
    if (parent != null) {
      for (final event in _events) {
        final index = event.tags.indexOf(id);
        if (index < 0) continue;
        if (event.tags.contains(parent)) {
          event.tags.removeAt(index);
        } else {
          event.tags[index] = parent;
        }
      }
      _tags.remove(tag);
      return;
    }

    final group = {
      id,
      for (final other in _tags)
        if (other.idParentTag == id) other.id,
    };
    if (body?['deleteEvents'] == true) {
      _events.removeWhere((event) => event.tags.any(group.contains));
    }
    for (final event in _events) {
      event.tags.removeWhere(group.contains);
    }
    _tags.removeWhere((other) => group.contains(other.id));
    for (final tagGroup in _groups) {
      tagGroup.members.removeWhere(group.contains);
    }
  }

  /// The stored name of a tag write, checked like the server does for a
  /// plain account: a category of the user other than Dates, a name that is
  /// not reserved for the date tags, the synonym rules.
  String _validateTag(Object? rawName, int idCategory, int? idParentTag) {
    final category = _category(idCategory);
    if (category == null || category.kind == 'date') {
      throw const LocalRefusal.badRequest('The given idCategory is not valid');
    }
    final name = _name(rawName, 'tag');
    if (isReservedTagName(name)) {
      throw const LocalRefusal.badRequest('The given tag is not accepted');
    }
    if (idParentTag != null) {
      final parent = _tag(idParentTag);
      if (parent == null) {
        throw const LocalRefusal.badRequest(
            'The given idParentTag is not valid');
      }
      if (parent.idParentTag != null) {
        throw const LocalRefusal.badRequest('A synonym cannot be a parent tag');
      }
      if (parent.idCategory != idCategory) {
        throw const LocalRefusal.badRequest(
            'A synonym must be in the same category as its parent');
      }
    }
    return name;
  }

  void _checkFreeTagName(String name, int idCategory) {
    if (_tags.any((tag) => tag.idCategory == idCategory && tag.name == name)) {
      throw const LocalRefusal.nameConflict(
          'A tag with this name already exists in the target category');
    }
  }

  // ----------------------------------------------------------- tag groups

  /// `POST /tagGroups`.
  int createGroup(Map<String, dynamic> body) {
    final idCategory = _int(body['idCategory'], 'idCategory');
    final (name, members) = _validateGroup(body, idCategory, null);
    final group = _Group(
        id: _newId(), name: name, idCategory: idCategory, members: members);
    _groups.add(group);
    return group.id;
  }

  /// `PATCH /tagGroups/:id`, full state; a group never changes category.
  void updateGroup(int id, Map<String, dynamic> body) {
    final group = _group(id);
    if (group == null) {
      throw const LocalRefusal.badRequest('The given group is not valid');
    }
    final (name, members) = _validateGroup(body, group.idCategory, id);
    group
      ..name = name
      ..members = members;
  }

  /// `DELETE /tagGroups/:id`: the shortcut only, never its tags.
  void deleteGroup(int id) {
    final group = _group(id);
    if (group == null) throw const LocalRefusal.notFound('tag group');
    _groups.remove(group);
  }

  (String, List<int>) _validateGroup(
      Map<String, dynamic> body, int idCategory, int? self) {
    final category = _category(idCategory);
    if (category == null || category.kind == 'date') {
      throw const LocalRefusal.badRequest('The given idCategory is not valid');
    }
    final rawMembers = body['members'];
    if (rawMembers is! List) {
      throw const LocalRefusal.badRequest('The given members are not valid');
    }
    final members = <int>[];
    for (final member in rawMembers) {
      if (member is! int) {
        throw const LocalRefusal.badRequest('The given members are not valid');
      }
      if (!members.contains(member)) members.add(member);
    }
    if (members.isEmpty) {
      throw const LocalRefusal.badRequest('A group needs at least one member');
    }
    for (final member in members) {
      final tag = _tag(member);
      if (tag == null ||
          tag.idParentTag != null ||
          tag.idCategory != idCategory) {
        throw const LocalRefusal.badRequest(
            'A member must be a main tag of the group category');
      }
    }
    final name = _name(body['name'], 'name');
    if (isReservedTagName(name)) {
      throw const LocalRefusal.badRequest('The given name is not accepted');
    }
    if (_groups.any((group) =>
        group.id != self &&
        group.idCategory == idCategory &&
        group.name == name)) {
      throw const LocalRefusal.nameConflict(
          'A tag group with this name already exists in the category');
    }
    return (name, members);
  }

  // --------------------------------------------------------------- events

  /// `POST /events`. [created] is false for a replay of an earlier create
  /// with the same `clientId`, which changes nothing.
  ({int id, bool created}) createEvent(Map<String, dynamic> body) {
    final clientId = body['clientId'];
    if (clientId is String) {
      for (final event in _events) {
        if (event.clientId == clientId) return (id: event.id, created: false);
      }
    }
    final event = _Event(
        id: _newId(),
        description: '',
        date: '',
        endDate: null,
        isOngoing: false,
        tags: [],
        clientId: clientId is String ? clientId : null);
    _writeEvent(event, body);
    _events.add(event);
    return (id: event.id, created: true);
  }

  /// `PATCH /events/:id`, full state: the date tags follow the new period.
  void updateEvent(int id, Map<String, dynamic> body) {
    final event = _event(id);
    if (event == null) throw const LocalRefusal.notFound('event');
    _writeEvent(event, body);
  }

  /// `DELETE /events/:id`.
  void deleteEvent(int id) {
    final event = _event(id);
    if (event == null) throw const LocalRefusal.notFound('event');
    _events.remove(event);
  }

  /// The period checks of the server (homl-web/docs/api.md, "Periods"),
  /// then the event's tags: the ones given, then the date tags of its
  /// period, created in Dates when missing. Date tags among the given ones
  /// are dropped: the period decides them.
  void _writeEvent(_Event event, Map<String, dynamic> body) {
    final start = _day(body['date'], 'date');
    final rawEnd = body['endDate'];
    var end = rawEnd == null ? null : _day(rawEnd, 'endDate');
    final isOngoing = body['isOngoing'] == true;
    if (end != null) {
      if (isOngoing) {
        throw const LocalRefusal.badRequest(
            'An ongoing period cannot have an end date');
      }
      if (end.isBefore(start)) {
        throw const LocalRefusal.badRequest(
            'The end date cannot precede the start date');
      }
      if (end.isAtSameMomentAs(start)) {
        end = null;
      } else if (end.isAfter(
          DateTime.utc(start.year + _maxPeriodYears, start.month, start.day))) {
        throw const LocalRefusal.badRequest(
            'The period cannot span more than 100 years');
      }
    }

    final rawTags = body['tagsId'] ?? const [];
    if (rawTags is! List) {
      throw const LocalRefusal.badRequest('The given tagsId are not valid');
    }
    final dates = _dateTagIds();
    final tags = <int>[];
    for (final id in rawTags) {
      if (id is! int || _tag(id) == null) {
        throw const LocalRefusal.badRequest('The given tagsId are not valid');
      }
      if (!dates.contains(id) && !tags.contains(id)) tags.add(id);
    }
    for (final name in periodDateTagNames(
        date: start, endDate: end, isOngoing: isOngoing)) {
      final id = _dateTag(name);
      if (!tags.contains(id)) tags.add(id);
    }

    final description = body['description'];
    event
      ..description = description is String ? description : ''
      ..date = _wireDay(start)
      ..endDate = end == null ? null : _wireDay(end)
      ..isOngoing = isOngoing
      ..tags = tags;
  }

  static const _maxPeriodYears = 100;

  /// The id of the date tag [name] (a month, a year, `Ongoing`), created in
  /// Dates on first use.
  int _dateTag(String name) {
    final dates = _categoryOfKind('date');
    if (dates == null) throw const LocalRefusal.badRequest('No Dates');
    for (final tag in _tags) {
      if (tag.idCategory == dates.id &&
          tag.name.toLowerCase() == name.toLowerCase()) {
        return tag.id;
      }
    }
    final tag = _Tag(id: _newId(), name: name, idCategory: dates.id);
    _tags.add(tag);
    return tag.id;
  }

  Set<int> _dateTagIds() {
    final dates = _categoryOfKind('date');
    return {
      for (final tag in _tags)
        if (tag.idCategory == dates?.id) tag.id,
    };
  }

  // -------------------------------------------------------------- helpers

  _Category? _category(int id) {
    for (final category in _categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  _Category? _categoryOfKind(String kind) {
    for (final category in _categories) {
      if (category.kind == kind) return category;
    }
    return null;
  }

  _Tag? _tag(int id) {
    for (final tag in _tags) {
      if (tag.id == id) return tag;
    }
    return null;
  }

  _Group? _group(int id) {
    for (final group in _groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  _Event? _event(int id) {
    for (final event in _events) {
      if (event.id == id) return event;
    }
    return null;
  }

  static int _int(Object? value, String field) {
    if (value is int) return value;
    throw LocalRefusal.badRequest('The given $field is not valid');
  }

  static int? _optionalInt(Object? value, String field) =>
      value == null ? null : _int(value, field);

  /// A name in the canonical form the server stores ("movie NIGHT" → "Movie
  /// Night").
  static String _name(Object? value, String field) {
    if (value is! String || value.trim().isEmpty) {
      throw LocalRefusal.badRequest('The given $field is not valid');
    }
    return normalizeTagName(value);
  }

  static String _categoryName(Object? value) => _name(value, 'category');

  static final _hexColor = RegExp(r'^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$');

  static String _color(Object? value) {
    if (value is String && _hexColor.hasMatch(value)) return value;
    throw const LocalRefusal.badRequest('The given color is not valid');
  }

  /// The calendar day of a wire date: the time part is dropped, as the
  /// server's `DATE` column does.
  static DateTime _day(Object? value, String field) {
    final parsed = value is String ? DateTime.tryParse(value) : null;
    if (parsed == null) {
      throw LocalRefusal.badRequest('The given $field is not valid');
    }
    final utc = parsed.toUtc();
    return DateTime.utc(utc.year, utc.month, utc.day);
  }

  /// A day as `GET /events` gives it: `2026-07-05T00:00:00Z`.
  static String _wireDay(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}T00:00:00Z';
}

/// Whether [name] (title-cased) is reserved for the date tags: a month, a
/// year (any four digits) or `Ongoing` — the server's `isReservedTagName`.
bool isReservedTagName(String name) =>
    dateTagMonths.contains(name) ||
    isOngoingTagName(name) ||
    _yearName.hasMatch(name);

final _yearName = RegExp(r'^[0-9]{4}$');

class _Category {
  final int id;
  String name;
  String color;
  final bool isLocked;
  final String kind;
  final String? clientId;

  _Category(
      {required this.id,
      required this.name,
      required this.color,
      required this.isLocked,
      required this.kind,
      this.clientId});

  factory _Category.fromJson(Object? json) {
    final map = json as Map;
    return _Category(
        id: map['id'] as int,
        name: map['name'] as String,
        color: map['color'] as String,
        isLocked: map['isLocked'] as bool,
        kind: map['kind'] as String,
        clientId: map['clientId'] as String?);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'isLocked': isLocked,
        'kind': kind,
        if (clientId != null) 'clientId': clientId,
      };
}

class _Tag {
  final int id;
  String name;
  int idCategory;
  int? idParentTag;

  _Tag(
      {required this.id,
      required this.name,
      required this.idCategory,
      this.idParentTag});

  factory _Tag.fromJson(Object? json) {
    final map = json as Map;
    return _Tag(
        id: map['id'] as int,
        name: map['name'] as String,
        idCategory: map['idCategory'] as int,
        idParentTag: map['idParentTag'] as int?);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'idCategory': idCategory,
        if (idParentTag != null) 'idParentTag': idParentTag,
      };

  /// As the API lists it, under a category or an event.
  Map<String, dynamic> toWire() => {
        'id': id,
        'tag': name,
        'idCategory': idCategory,
        'idParentTag': idParentTag,
      };
}

class _Group {
  final int id;
  String name;
  int idCategory;
  List<int> members;

  _Group(
      {required this.id,
      required this.name,
      required this.idCategory,
      required this.members});

  factory _Group.fromJson(Object? json) {
    final map = json as Map;
    return _Group(
        id: map['id'] as int,
        name: map['name'] as String,
        idCategory: map['idCategory'] as int,
        members: [for (final id in map['members'] as List) id as int]);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'idCategory': idCategory,
        'members': [...members],
      };
}

class _Event {
  final int id;
  String description;
  String date;
  String? endDate;
  bool isOngoing;
  List<int> tags;
  final String? clientId;

  _Event(
      {required this.id,
      required this.description,
      required this.date,
      required this.endDate,
      required this.isOngoing,
      required this.tags,
      this.clientId});

  factory _Event.fromJson(Object? json) {
    final map = json as Map;
    return _Event(
        id: map['id'] as int,
        description: map['description'] as String,
        date: map['date'] as String,
        endDate: map['endDate'] as String?,
        isOngoing: map['isOngoing'] as bool,
        tags: [for (final id in map['tags'] as List) id as int],
        clientId: map['clientId'] as String?);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'description': description,
        'date': date,
        if (endDate != null) 'endDate': endDate,
        'isOngoing': isOngoing,
        'tags': [...tags],
        if (clientId != null) 'clientId': clientId,
      };
}
