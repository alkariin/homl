import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/helpers/tag_usage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeDateFormatting);

  Tag tag(int id, String name, {int? parent}) =>
      Tag(id: id, tag: name, idCategory: 1, idParentTag: parent);
  Event event(int id, List<Tag> tags) => Event(
      id: id,
      description: '',
      date: DateTime(2026),
      isOngoing: false,
      tags: tags);

  final zoe = tag(1, 'Zoé');
  final zozo = tag(2, 'Zozo', parent: 1);
  final emile = tag(3, 'Émile');
  final fred = tag(4, 'Fred');
  final december = tag(5, 'December');

  test('a synonym counts for its main tag, once per event', () {
    final counts = tagEventCounts([
      event(1, [zoe]),
      event(2, [zozo, fred]),
      event(3, [zoe, zozo]),
    ]);

    expect(counts, {1: 3, 4: 1});
  });

  test('the most used come first, the others keep their order', () {
    expect(
        sortedTags([emile, fred, zoe], TagSort.usage,
            counts: {1: 3}, locale: 'en'),
        [zoe, emile, fred]);
  });

  test('by name, accents aside and as shown in the language', () {
    expect(
        sortedTags([zoe, fred, emile, december], TagSort.name,
            counts: {1: 3}, locale: 'fr'),
        // "Décembre" in French.
        [december, emile, fred, zoe]);
  });

  test('a tag is found by its name, its synonyms or its shown name', () {
    final category = Category(
        id: 1,
        category: 'Persons',
        color: '#fff',
        isLocked: false,
        tags: [zoe, zozo, emile, fred, december]);

    expect(tagsMatching(category, 'zoz', 'fr'), {1});
    expect(tagsMatching(category, ' EMI ', 'fr'), {3});
    expect(tagsMatching(category, 'déc', 'fr'), {5});
    expect(tagsMatching(category, 'nobody', 'fr'), isEmpty);
  });

  test('the order picked is kept on the device', () async {
    FlutterSecureStorage.setMockInitialValues({});

    expect(await loadTagSort(), TagSort.usage);
    await saveTagSort(TagSort.name);
    expect(await loadTagSort(), TagSort.name);
  });
}
