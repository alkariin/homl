import 'dart:developer';

import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/helpers/date_tags.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/local_storage_manager.dart';

/// How many of [events] carry each main tag, by its id: a synonym counts for
/// its main tag, and an event carrying both counts once.
Map<int, int> tagEventCounts(List<Event> events) {
  final counts = <int, int>{};
  for (final event in events) {
    for (final id in {
      for (final tag in event.tags) tag.idParentTag ?? tag.id
    }) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
  }
  return counts;
}

/// The order of the tags on a category's page.
enum TagSort { usage, name }

/// [tags] in the order of [sort]: the most used first ([counts], see
/// [tagEventCounts]; those used as much keep their order), or by the name
/// shown in [locale], accents and case aside.
List<Tag> sortedTags(List<Tag> tags, TagSort sort,
    {required Map<int, int> counts, required String locale}) {
  final names = {
    if (sort == TagSort.name)
      for (final tag in tags)
        tag.id: foldForSearch(localizedTagName(tag.tag, locale))
  };
  // List.sort is not stable: the place in [tags] settles the ties.
  final indexed = tags.indexed.toList()
    ..sort((a, b) {
      final order = switch (sort) {
        TagSort.usage => (counts[b.$2.id] ?? 0).compareTo(counts[a.$2.id] ?? 0),
        TagSort.name => names[a.$2.id]!.compareTo(names[b.$2.id]!),
      };
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return [for (final (_, tag) in indexed) tag];
}

/// The ids of the main tags of [category] that [query] finds: by their name,
/// as stored or as shown in [locale], or by one of their synonyms. Matched
/// like the tag inputs do, case and accents aside.
Set<int> tagsMatching(Category category, String query, String locale) {
  final needle = foldForSearch(query.trim());
  return {
    for (final tag in category.tags)
      if (foldForSearch(tag.tag).contains(needle) ||
          foldForSearch(localizedTagName(tag.tag, locale)).contains(needle))
        tag.idParentTag ?? tag.id
  };
}

/// The order last picked on this device; the most used first until then.
Future<TagSort> loadTagSort() async {
  try {
    final saved = await LocalStorageManager.getValue(LocalStorageKey.tagSort);
    return TagSort.values.asNameMap()[saved] ?? TagSort.usage;
  } catch (error) {
    log('Failed to read the tag order', name: 'TagSort', error: error);
    return TagSort.usage;
  }
}

Future<void> saveTagSort(TagSort sort) async {
  try {
    await LocalStorageManager.setValue(LocalStorageKey.tagSort, sort.name);
  } catch (error) {
    log('Failed to save the tag order', name: 'TagSort', error: error);
  }
}
