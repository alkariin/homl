import 'package:flutter_test/flutter_test.dart';
import 'package:homl/data/local/local_database.dart';

/// The rules of the no-server mode's database: each is the Go backend's for
/// a plain account (homl-web/docs/api.md), so the app behaves the same with
/// or without a server.
void main() {
  late LocalDatabase db;

  setUp(() {
    db = LocalDatabase.seeded(language: 'fr', generation: 'g1');
  });

  Map<String, dynamic> categoryNamed(String name) =>
      db.categories().firstWhere((c) => c['category'] == name);
  int idOf(String category) => categoryNamed(category)['id'] as int;
  List<Map<String, dynamic>> tagsOf(String category) =>
      (categoryNamed(category)['tags'] as List).cast<Map<String, dynamic>>();
  List<String> tagNames(Map<String, dynamic> event) =>
      [for (final tag in event['tags'] as List) (tag as Map)['tag'] as String];
  Matcher refused(int status, [String? code]) => throwsA(isA<LocalRefusal>()
      .having((r) => r.status, 'status', status)
      .having((r) => r.code, 'code', code));

  int tag(String name, String category, {int? parent}) => db.createTag({
        'tag': name,
        'idCategory': idOf(category),
        if (parent != null) 'idParentTag': parent,
      });
  int event(String date, List<int> tags,
          {String? endDate, bool ongoing = false, String? description}) =>
      db.createEvent({
        'date': date,
        'endDate': endDate,
        'isOngoing': ongoing,
        'tagsId': tags,
        if (description != null) 'description': description,
      }).id;

  group('a fresh account', () {
    test('has the three categories of a registration', () {
      expect(db.categories().map((c) => (c['category'], c['kind'])), [
        ('Dates', 'date'),
        ('Persons', 'person'),
        ('Others', 'other'),
      ]);
      expect(categoryNamed('Dates')['isLocked'], isTrue);
      expect(categoryNamed('Persons')['isLocked'], isFalse);
      expect(categoryNamed('Others')['color'], '#999999');
      expect(db.events(), isEmpty);
    });

    test('settings: the language picked, never encrypted', () {
      expect(db.settings(), {
        'language': 'fr',
        'defaultScreen': false,
        'isE2eeEnabled': false,
        'dataGeneration': 'g1',
      });
      db.putSettings({'language': 'de', 'defaultScreen': true});
      expect(db.settings()['language'], 'de');
      expect(db.settings()['defaultScreen'], isTrue);
      expect(() => db.putSettings({'language': 'xx', 'defaultScreen': true}),
          refused(400));
    });

    test('reads back what it wrote', () {
      final alice = tag('alice', 'Persons');
      event('2026-07-05T00:00:00.000Z', [alice], description: 'beach');

      final copy = LocalDatabase.fromJson(db.toJson());

      expect(copy.categories(), db.categories());
      expect(copy.events(), db.events());
      expect(copy.etag, db.etag);
      expect(() => LocalDatabase.fromJson({...db.toJson(), 'v': 99}),
          throwsFormatException);
    });
  });

  group('tags', () {
    test('are stored title-cased, unique per category', () {
      final id = tag('movie NIGHT', 'Others');
      expect(tagsOf('Others').single, {
        'id': id,
        'tag': 'Movie Night',
        'idCategory': idOf('Others'),
        'idParentTag': null,
      });
      expect(() => tag('Movie night', 'Others'),
          refused(409, 'TAG_NAME_CONFLICT'));
      // Another category may hold the same name.
      tag('Movie Night', 'Persons');
    });

    test('refuse the names of the date tags and the Dates category', () {
      expect(() => tag('july', 'Others'), refused(400));
      expect(() => tag('Ongoing', 'Others'), refused(400));
      expect(() => tag('1984', 'Others'), refused(400));
      expect(() => tag('Hiking', 'Dates'), refused(400));
      expect(() => tag('  ', 'Others'), refused(400));
    });

    test('synonyms: one level, same category', () {
      final alice = tag('Alice', 'Persons');
      final ali = tag('Ali', 'Persons', parent: alice);
      expect(() => tag('Al', 'Persons', parent: ali), refused(400));
      expect(() => tag('Lissa', 'Others', parent: alice), refused(400));
      // A tag with synonyms cannot become one.
      final bob = tag('Bob', 'Persons');
      expect(
          () => db.updateTag(alice, {
                'tag': 'Alice',
                'idCategory': idOf('Persons'),
                'idParentTag': bob,
              }),
          refused(400));
    });

    test('a main tag moving takes its synonyms along', () {
      final custom =
          db.createCategory({'category': 'friends', 'color': '#ff8800'}).id;
      final alice = tag('Alice', 'Persons');
      tag('Ali', 'Persons', parent: alice);

      db.updateTag(alice, {'tag': 'Alice', 'idCategory': custom});

      expect(tagsOf('Persons'), isEmpty);
      expect(tagsOf('Friends').map((t) => t['tag']), ['Alice', 'Ali']);
    });

    test('a move is refused when a synonym would clash', () {
      final alice = tag('Alice', 'Persons');
      tag('Ali', 'Persons', parent: alice);
      tag('Ali', 'Others');

      expect(
          () => db
              .updateTag(alice, {'tag': 'Alice', 'idCategory': idOf('Others')}),
          refused(409, 'TAG_NAME_CONFLICT'));
    });

    test('renaming onto its own synonym clashes', () {
      final alice = tag('Alice', 'Persons');
      tag('Ali', 'Persons', parent: alice);
      expect(
          () => db
              .updateTag(alice, {'tag': 'Ali', 'idCategory': idOf('Persons')}),
          refused(409, 'TAG_NAME_CONFLICT'));
    });

    test('date tags cannot be edited or deleted', () {
      event('2026-07-05T00:00:00Z', []);
      final july = tagsOf('Dates').firstWhere((t) => t['tag'] == 'July');
      expect(
          () => db.updateTag(
              july['id'] as int, {'tag': 'Juli', 'idCategory': idOf('Others')}),
          refused(403));
      expect(() => db.deleteTag(july['id'] as int, null), refused(403));
    });

    test('a deleted synonym hands its events to its main tag', () {
      final alice = tag('Alice', 'Persons');
      final ali = tag('Ali', 'Persons', parent: alice);
      final both = event('2026-07-05T00:00:00Z', [alice, ali]);
      final one = event('2026-07-06T00:00:00Z', [ali]);

      db.deleteTag(ali, null);

      final events = {for (final e in db.events()) e['id']: e};
      expect(tagNames(events[both]!), ['Alice', 'July', '2026']);
      expect(tagNames(events[one]!), ['Alice', 'July', '2026']);
    });

    test('a deleted main tag takes its synonyms, its events on request', () {
      final alice = tag('Alice', 'Persons');
      final ali = tag('Ali', 'Persons', parent: alice);
      final bob = tag('Bob', 'Persons');
      final kept = event('2026-07-05T00:00:00Z', [ali, bob]);

      db.deleteTag(alice, {'deleteEvents': false});
      expect(tagsOf('Persons').map((t) => t['tag']), ['Bob']);
      expect(tagNames(db.events().single), ['Bob', 'July', '2026']);
      expect(db.events().single['id'], kept);

      db.deleteTag(bob, {'deleteEvents': true});
      expect(db.events(), isEmpty);
    });

    test('usage counts the synonym group, and what only it tags', () {
      final alice = tag('Alice', 'Persons');
      final ali = tag('Ali', 'Persons', parent: alice);
      final bob = tag('Bob', 'Persons');
      event('2026-07-05T00:00:00Z', [ali]);
      event('2026-07-06T00:00:00Z', [alice, bob]);
      event('2026-07-07T00:00:00Z', [bob]);

      expect(db.tagUsage(alice), {'events': 2, 'exclusiveEvents': 1});
      expect(db.tagUsage(ali), {'events': 2, 'exclusiveEvents': 1});
      expect(db.categoryUsage(idOf('Persons')),
          {'tags': 3, 'events': 3, 'exclusiveEvents': 3});
    });
  });

  group('events', () {
    test('get the date tags of their period, created on first use', () {
      final id = event('2026-11-20T00:00:00.000Z', [],
          endDate: '2027-01-03T00:00:00.000Z');
      expect(tagNames(db.events().single),
          ['November', '2026', 'December', 'January', '2027']);
      expect(tagsOf('Dates'), hasLength(5));

      // An open period: its start, plus Ongoing.
      db.updateEvent(id, {
        'date': '2026-11-20T00:00:00Z',
        'isOngoing': true,
        'tagsId': [],
      });
      expect(tagNames(db.events().single), ['November', '2026', 'Ongoing']);
      // Date tags sent along are the period's to decide.
      final ongoing = tagsOf('Dates').firstWhere((t) => t['tag'] == 'Ongoing');
      db.updateEvent(id, {
        'date': '2026-11-20T00:00:00Z',
        'tagsId': [ongoing['id']],
      });
      expect(tagNames(db.events().single), ['November', '2026']);
    });

    test('periods follow the server rules', () {
      expect(
          () => event('2026-07-05T00:00:00Z', [],
              endDate: '2026-07-04T00:00:00Z'),
          refused(400));
      expect(
          () => event('2026-07-05T00:00:00Z', [],
              endDate: '2026-07-06T00:00:00Z', ongoing: true),
          refused(400));
      expect(
          () => event('1900-07-05T00:00:00Z', [],
              endDate: '2026-07-06T00:00:00Z'),
          refused(400));
      // The same day is a single day.
      event('2026-07-05T00:00:00Z', [], endDate: '2026-07-05T00:00:00Z');
      expect(db.events().single['endDate'], isNull);
      expect(db.events().single['date'], '2026-07-05T00:00:00Z');
    });

    test('unknown tags are refused', () {
      expect(() => event('2026-07-05T00:00:00Z', [999]), refused(400));
    });

    test('are listed latest day first, latest created first', () {
      final first = event('2026-07-05T00:00:00Z', []);
      final second = event('2026-07-05T00:00:00Z', []);
      final older = event('2025-01-01T00:00:00Z', []);
      final newer = event('2026-12-01T00:00:00Z', []);
      expect(db.events().map((e) => e['id']), [newer, second, first, older]);
    });

    test('a create replayed with its clientId changes nothing', () {
      final body = {
        'date': '2026-07-05T00:00:00Z',
        'tagsId': <int>[],
        'clientId': 'c-1',
      };
      final first = db.createEvent(body);
      final replay = db.createEvent({...body, 'description': 'other'});
      expect(first.created, isTrue);
      expect(replay.created, isFalse);
      expect(replay.id, first.id);
      expect(db.events(), hasLength(1));
    });

    test('deleting an unknown event is a 404, read as done', () {
      expect(() => db.deleteEvent(42), refused(404));
    });
  });

  group('categories', () {
    test('locked ones cannot change', () {
      expect(
          () => db.updateCategory(
              idOf('Others'), {'category': 'Misc', 'color': '#000000'}),
          refused(403));
      expect(() => db.deleteCategory(idOf('Dates'), {}), refused(403));
      expect(() => db.createCategory({'category': 'Work', 'color': 'red'}),
          refused(400));
    });

    test('deleted with moveTags: tags and groups go to Others', () {
      final work =
          db.createCategory({'category': 'work', 'color': '#123456'}).id;
      final acme = db.createTag({'tag': 'Acme', 'idCategory': work});
      db.createGroup({
        'name': 'Clients',
        'idCategory': work,
        'members': [acme]
      });

      db.deleteCategory(work, {'moveTags': true});

      expect(tagsOf('Others').map((t) => t['tag']), ['Acme']);
      expect((categoryNamed('Others')['groups'] as List).single['name'],
          'Clients');
    });

    test('moveTags is refused when Others holds the name', () {
      final work =
          db.createCategory({'category': 'Work', 'color': '#123456'}).id;
      db.createTag({'tag': 'Acme', 'idCategory': work});
      tag('Acme', 'Others');

      expect(() => db.deleteCategory(work, {'moveTags': true}),
          refused(409, 'TAG_NAME_CONFLICT'));
    });

    test('deleted with its events, or keeping them', () {
      final work =
          db.createCategory({'category': 'Work', 'color': '#123456'}).id;
      final acme = db.createTag({'tag': 'Acme', 'idCategory': work});
      final bob = tag('Bob', 'Persons');
      event('2026-07-05T00:00:00Z', [acme, bob]);

      final copy = LocalDatabase.fromJson(db.toJson());
      copy.deleteCategory(work, {'moveTags': false, 'deleteEvents': true});
      expect(copy.events(), isEmpty);

      db.deleteCategory(work, {'moveTags': false});
      expect(tagNames(db.events().single), ['Bob', 'July', '2026']);
    });
  });

  group('tag groups', () {
    test('hold main tags of their category, under a free name', () {
      final alice = tag('Alice', 'Persons');
      final ali = tag('Ali', 'Persons', parent: alice);
      final football = tag('Football', 'Others');
      final persons = idOf('Persons');

      expect(
          () => db.createGroup({
                'name': 'Family',
                'idCategory': persons,
                'members': [ali]
              }),
          refused(400));
      expect(
          () => db.createGroup({
                'name': 'Family',
                'idCategory': persons,
                'members': [football]
              }),
          refused(400));
      expect(
          () => db.createGroup(
              {'name': 'Family', 'idCategory': persons, 'members': []}),
          refused(400));
      expect(
          () => db.createGroup({
                'name': 'May',
                'idCategory': persons,
                'members': [alice]
              }),
          refused(400));

      db.createGroup({
        'name': 'family',
        'idCategory': persons,
        'members': [alice, alice]
      });
      expect((categoryNamed('Persons')['groups'] as List).single, {
        'id': isA<int>(),
        'name': 'Family',
        'members': [alice]
      });
      expect(
          () => db.createGroup({
                'name': 'Family',
                'idCategory': persons,
                'members': [alice]
              }),
          refused(409, 'TAG_NAME_CONFLICT'));
    });

    test('follow their members', () {
      final alice = tag('Alice', 'Persons');
      final bob = tag('Bob', 'Persons');
      final carol = tag('Carol', 'Persons');
      final persons = idOf('Persons');
      final group = db.createGroup({
        'name': 'Family',
        'idCategory': persons,
        'members': [alice, bob, carol]
      });
      List<int> members() => [
            for (final id in (categoryNamed('Persons')['groups'] as List)
                .firstWhere((g) => g['id'] == group)['members'] as List)
              id as int
          ];

      // Bob turned synonym of Alice: Alice already there, Bob leaves.
      db.updateTag(
          bob, {'tag': 'Bob', 'idCategory': persons, 'idParentTag': alice});
      expect(members(), [alice, carol]);

      // Carol moves away: she leaves the group.
      db.updateTag(carol, {'tag': 'Carol', 'idCategory': idOf('Others')});
      expect(members(), [alice]);

      // Alice deleted: the group stays, empty.
      db.deleteTag(alice, null);
      expect(members(), isEmpty);
    });
  });

  test('every write changes the fingerprint of the reads', () {
    final before = db.etag;
    db.touch();
    expect(db.etag, isNot(before));
  });
}
