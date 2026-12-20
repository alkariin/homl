import 'package:homl/components/tag_input.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/data/models/tag_group.dart';

/// Stored names of the tags [group] stands for, in the group's order. An id
/// the category no longer lists (a tag deleted meanwhile) is skipped.
List<String> tagGroupMemberNames(Category category, TagGroup group) {
  final names = {for (final tag in category.tags) tag.id: tag.tag};
  return [
    for (final id in group.members)
      if (names[id] case final name?) name
  ];
}

/// The tag groups of [categories] as tag input suggestions: picking one adds
/// its tags (see [TagChipData.members]). The chip wears the category color;
/// the Others groups keep the default input styling, like the Others tags.
/// A group with no tag left would add nothing and is not offered.
List<TagChipData> tagGroupSuggestions(List<Category> categories) => [
      for (final category in categories)
        for (final group in category.groups)
          if (tagGroupMemberNames(category, group) case final members
              when members.isNotEmpty)
            TagChipData(
              id: group.id,
              name: group.name,
              color: category.color,
              highlightColor:
                  category.kind == CategoryKind.other ? null : category.color,
              members: members,
            ),
    ];

/// A section of a category card: the main tags [group] holds, or those no
/// group holds when [group] is null.
class TagSection {
  final TagGroup? group;
  final List<Tag> tags;

  const TagSection(this.group, this.tags);
}

/// The main tags of [category] filed by group, for a category that has
/// groups: a section per group, then the tags no group holds ("No group",
/// left out when there are none). Tags keep the category's order; a tag in
/// two groups is listed in both. [hidden] tags are left out (the tag being
/// made a synonym, in the picker), which can leave a section empty.
List<TagSection> tagSections(Category category, {Set<int> hidden = const {}}) {
  final mainTags = [
    for (final tag in category.tags)
      if (tag.idParentTag == null && !hidden.contains(tag.id)) tag
  ];
  final grouped = <int>{};
  final sections = [
    for (final group in category.groups)
      TagSection(group, [
        for (final tag in mainTags)
          if (group.members.contains(tag.id)) tag
      ]),
  ];
  for (final section in sections) {
    grouped.addAll(section.tags.map((tag) => tag.id));
  }
  final rest = [
    for (final tag in mainTags)
      if (!grouped.contains(tag.id)) tag
  ];
  return [...sections, if (rest.isNotEmpty) TagSection(null, rest)];
}
