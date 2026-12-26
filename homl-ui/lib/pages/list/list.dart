import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:homl/l10n/app_localizations.dart';

import 'package:homl/components/tag.dart' as components;
import 'package:homl/components/tag_input.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/helpers/categories.dart';
import 'package:homl/helpers/category_labels.dart';
import 'package:homl/helpers/colors.dart' as palette;
import 'package:homl/helpers/date_tags.dart';
import 'package:homl/helpers/event_feed.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/last_time.dart';
import 'package:homl/helpers/on_this_day.dart';
import 'package:homl/helpers/ongoing.dart';
import 'package:homl/helpers/tag_groups.dart';
import 'package:homl/helpers/timeline.dart';
import 'package:homl/pages/categories/view/category_management.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/list/bloc/list_cubit.dart';
import 'package:homl/pages/list/view/activity_calendar.dart';
import 'package:homl/pages/list/view/event_detail_sheet.dart';
import 'package:homl/pages/list/view/event_feed.dart';
import 'package:homl/pages/list/view/feed_scroll_view.dart';
import 'package:homl/pages/list/view/group_mode_pill.dart';
import 'package:homl/pages/list/view/last_time_summary.dart';
import 'package:homl/pages/list/view/on_this_day_strip.dart';
import 'package:homl/pages/list/view/ongoing_panel.dart';
import 'package:homl/pages/list/view/tag_timeline.dart';

class ListPage extends StatelessWidget {
  /// Chip of a term looked up in the descriptions: a neutral grey, so it
  /// never reads as a category.
  static const String _textChipColor = '#e8eaed';

  /// Reports the tag being typed to the app bar mark (see [AppBarMark]);
  /// null when the page is shown without one.
  final ValueNotifier<String?>? typedTag;

  const ListPage({this.typedTag, super.key});

  static Route<void> route() {
    return MaterialPageRoute<void>(builder: (_) => const ListPage());
  }

  /// The chip of a search term. Named after the term as typed ("-Bob"), so
  /// the field knows it is chipped and a tap hands it back for removal. A
  /// term naming a tag wears that tag; any other one is printed in quotes.
  static TagChipData _chipOf(SearchTerm term, HomeState home, String locale,
      AppLocalizations localization) {
    final category = term.category
        ? categoriesNamed(home.categories, term.text).firstOrNull
        : null;
    if (category != null) {
      final whole = wholeCategoryChip(category, localization);
      return TagChipData(
          id: -1,
          name: term.typed,
          displayName: whole.displayName,
          color: whole.color,
          members: whole.members,
          wholeCategory: whole.wholeCategory,
          excluded: term.exclude);
    }
    // A group naming no group anymore (or a category, above) falls back to a
    // tag or a text, as it searches (see searchEvents).
    final members = term.group
        ? groupMemberNames(home.categories, term.text)
        : const <String>[];
    if (members.isNotEmpty) {
      final first = home.allTagsMap[members.first];
      return TagChipData(
          id: -1,
          name: term.typed,
          color: first?.color,
          members: members,
          excluded: term.exclude);
    }
    final tag = home.allTagsMap[term.tagName];
    if (tag != null) {
      return TagChipData(
          id: tag.id,
          name: term.typed,
          displayName: localizedTagName(tag.tagName, locale),
          color: tag.color,
          excluded: term.exclude);
    }
    return TagChipData(
        id: -1,
        name: term.typed,
        displayName: '\u201c${term.text}\u201d',
        color: _textChipColor,
        excluded: term.exclude);
  }

  /// The search term [chip] stands for, if it is still set: the one of its
  /// kind or, for a plain chip, a group or a category that fell back to one.
  static SearchTerm? _termOf(List<SearchTerm> terms, TagChipData chip) {
    final named = terms.where((term) => term.typed == chip.name);
    final same = named.where((term) =>
        term.group == chip.isGroup && term.category == chip.isCategory);
    return same.firstOrNull ??
        (chip.isGroup || chip.isCategory ? null : named.firstOrNull);
  }

  /// "Mar 3, 2019 – Aug 12, 2021", or the one day; "2024" or "July 2024" for
  /// a whole year or month, as the timeline picks them.
  static String _rangeLabel(DayRange range, String locale) {
    final DayRange(:first, :last) = range;
    if (first.day == 1 && last.add(const Duration(days: 1)).day == 1) {
      if (first.year == last.year && first.month == 1 && last.month == 12) {
        return DateFormat.y(locale).format(first);
      }
      if (first.year == last.year && first.month == last.month) {
        return DateFormat.yMMMM(locale).format(first);
      }
    }
    final format = DateFormat.yMMMd(locale);
    return first == last
        ? format.format(first)
        : '${format.format(first)} \u2013 ${format.format(last)}';
  }

  @override
  Widget build(BuildContext context) {
    var localization = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();

    // The filtering is local (see ListCubit): network errors surface through
    // the HomeCubit listener, so this page has no error modal of its own.
    return BlocBuilder<HomeCubit, HomeState>(builder: (context, homeState) {
      // Tags of the Others category keep the default input styling while
      // suggested: only "real" categories tint the field and the logo.
      final otherCategoryIds = homeState.categories
          .where((category) => category.kind == CategoryKind.other)
          .map((category) => category.id)
          .toSet();

      final dateIds = dateCategoryIds(homeState.categories);

      // Printed next to each suggestion, translated like the Categories tab.
      final categoryLabels = {
        for (final category in homeState.categories)
          category.id: localizedCategoryName(category, localization),
      };

      return BlocBuilder<ListCubit, ListState>(builder: (context, listState) {
        // The tags map comes from the categories fetch: prefer it over the
        // category carried by the event payload, which a cached event may
        // have taken before a tag was moved.
        bool isDateTag(Tag tag) {
          final idCategory =
              homeState.allTagsMap[tag.tag]?.idCategory ?? tag.idCategory;
          return idCategory != null && dateIds.contains(idCategory);
        }

        // What goes on is called by its tags, there is no room for chips;
        // the first line of the description otherwise.
        String eventLabel(Event event) {
          final names = [
            for (final tag in event.tags)
              if (!isDateTag(tag)) localizedTagName(tag.tag, locale),
          ];
          if (names.isNotEmpty) return names.join(' \u00b7 ');
          return event.description.trim().split('\n').first.trim();
        }

        // Its dot wears the color of its first tag in a real category. The
        // pale Others grey would vanish on the light background: such a
        // dot, like an untagged one, is drawn in the darker neutral grey.
        String? eventColor(Event event) {
          for (final tag in event.tags) {
            if (isDateTag(tag)) continue;
            final view = homeState.allTagsMap[tag.tag];
            if (view != null && !otherCategoryIds.contains(view.idCategory)) {
              return view.color;
            }
          }
          return null;
        }

        // Both worked out at render time, like the period lengths: never
        // stored, so never a day behind. "On this day" over the whole list,
        // "Last time" over the results of a search.
        final today = DateTime.now();
        // The strip opens the list only: the timeline is a view of its own.
        final memories = listState.isSearching || listState.timeline
            ? const <Memory>[]
            : eventsOnThisDay(homeState.events, today);
        // So does the "Ongoing" panel, above it: what goes on now first.
        final ongoing = listState.isSearching || listState.timeline
            ? const <Event>[]
            : ongoingEvents(homeState.events, today);
        final lastTime =
            listState.isSearching ? lastTimeOf(listState.events, today) : null;
        final feed =
            eventFeed(listState.events, collapsed: listState.collapsed);

        // The activity calendar shows what the terms find, whatever day
        // range narrows the results: picking a day must not empty it. The
        // timeline does without: it is a calendar of its own.
        final activity = listState.terms.isEmpty || listState.timeline
            ? null
            : searchEvents(homeState.events, homeState.categories,
                terms: listState.terms, today: today);
        // In the color of the first tag asked for in a real category (a
        // group's first tag).
        String? activityColor;
        for (final name in listState.chosenTagNames(homeState.categories)) {
          final view = homeState.allTagsMap[name];
          if (view != null && !otherCategoryIds.contains(view.idCategory)) {
            activityColor = view.color;
            break;
          }
        }
        final range = listState.range;

        // Above the list, scrolling with it.
        final headers = <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            sliver: SliverToBoxAdapter(
                child: _ViewSwitch(timeline: listState.timeline)),
          ),
          if (ongoing.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 22),
                child: OngoingPanel(
                  events: ongoing,
                  label: eventLabel,
                  color: eventColor,
                  onTap: (event) => showEventDetailSheet(context, event: event),
                  today: today,
                ),
              ),
            ),
          if (memories.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 22),
                child: OnThisDayStrip(
                  memories: memories,
                  tagColorResolver: (tagName) =>
                      homeState.allTagsMap[tagName]?.color,
                  isDateTag: isDateTag,
                  onTap: (event) => showEventDetailSheet(context, event: event),
                  today: today,
                ),
              ),
            ),
          if (lastTime != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              sliver: SliverToBoxAdapter(
                child: LastTimeSummary(lastTime: lastTime, today: today),
              ),
            ),
          if (activity != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              sliver: SliverToBoxAdapter(
                child: ActivityCalendar(
                  events: activity,
                  today: today,
                  color: activityColor,
                  selected: range,
                  // A tap narrows to that day; on the day already
                  // picked, lifts it.
                  onDayTap: (day) {
                    final picked = DayRange(day, day);
                    context
                        .read<ListCubit>()
                        .setRange(picked == range ? null : picked);
                  },
                ),
              ),
            ),
        ];

        // Transparent: the home page's background shows through.
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
            child: TagInput(
              labelText: localization.list_filterLabel,
              hintText: localization.list_filterHint,
              showSearchIcon: true,
              // "-Bob" leaves Bob's events out (see SearchTerm.parse).
              allowExclusion: true,
              // The range comes first, a tap lifts it like any chip.
              leading: [
                if (range != null)
                  components.Tag(
                    id: -1,
                    text: _rangeLabel(range, locale),
                    color: palette.yellowHex,
                    isDate: true,
                    large: true,
                    onTap: () => context.read<ListCubit>().setRange(null),
                    onDeleteTag: (_) =>
                        context.read<ListCubit>().setRange(null),
                  ),
              ],
              tags: listState.terms
                  .map((term) => _chipOf(term, homeState, locale, localization))
                  .toList(),
              suggestions: [
                ...homeState.allTagsMap.values.map((tagView) => TagChipData(
                    id: tagView.id,
                    name: tagView.tagName,
                    displayName: localizedTagName(tagView.tagName, locale),
                    color: tagView.color,
                    category: categoryLabels[tagView.idCategory],
                    highlightColor:
                        otherCategoryIds.contains(tagView.idCategory)
                            ? null
                            : tagView.color)),
                // A group is one filter: the events carrying one of its
                // tags, or all of them once its pill is switched.
                ...tagGroupSuggestions(homeState.categories),
                // So is a whole category. Not Dates: every event has some.
                for (final category in homeState.categories)
                  if (!isDateCategory(category) && category.tags.isNotEmpty)
                    wholeCategoryChip(category, localization),
              ],
              onAddTag: (typed) =>
                  context.read<ListCubit>().addTypedTerm(typed),
              onAddGroup: (typed) => context.read<ListCubit>().addGroup(typed),
              onAddCategory: (typed) =>
                  context.read<ListCubit>().addCategory(typed),
              onRemoveTag: (chip) {
                final cubit = context.read<ListCubit>();
                final term = _termOf(cubit.state.terms, chip);
                if (term != null) cubit.removeTerm(term);
              },
              // An included group says whether it asks for one of its tags
              // or all; a tap on the pill switches.
              chipTrailing: (chip) {
                final term = _termOf(listState.terms, chip);
                if (term == null || !chip.isGroup || term.exclude) return null;
                return GroupModePill(
                  all: term.all,
                  color: chip.color,
                  onTap: () => context.read<ListCubit>().toggleGroupAll(term),
                );
              },
              // The button next to the field browses the categories; a
              // tap on a tag inserts it as a search filter.
              browseLabel: localization.categories_browseTags,
              onBrowse: () => showTagPickerSheet(
                context,
                onTagSelected: (tag) =>
                    context.read<ListCubit>().addTag(tag.tagName),
                onGroupSelected: (group) =>
                    context.read<ListCubit>().addGroup(group.name),
                onCategorySelected: (category) =>
                    context.read<ListCubit>().addCategory(category.category),
              ),
              // The app bar mark follows the tag being typed, then the
              // filters already chosen.
              onSuggestionChanged: (name) => typedTag?.value = name,
            ),
          ),
          Expanded(
            child: listState.loading
                ? const Center(child: CircularProgressIndicator())
                // Pull down to fetch the events again (the list is local:
                // without this, only a restart or a write refreshed it).
                : RefreshIndicator(
                    onRefresh: () => context.read<HomeCubit>().refresh(),
                    child: listState.events.isEmpty
                        ? LayoutBuilder(
                            // Scrollable, so the pull works on an empty list too.
                            builder: (context, constraints) => ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  children: [
                                    SizedBox(
                                        height: constraints.maxHeight,
                                        child: Center(
                                            child: Text(
                                                localization.list_noEvents))),
                                  ],
                                ))
                        : listState.timeline
                            ? CustomScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                slivers: [
                                  ...headers,
                                  TagTimeline(
                                    timeline: timelineOf(
                                        listState.events, homeState.categories,
                                        today: today, range: range),
                                    today: today,
                                    expanded: listState.expanded,
                                    onToggle: (category) => context
                                        .read<ListCubit>()
                                        .toggleCategory(category.id),
                                    onShow: (category, tag, range) => context
                                        .read<ListCubit>()
                                        .showPicked(
                                            tag == null
                                                ? SearchTerm(category.category,
                                                    category: true)
                                                : SearchTerm(tag.tag),
                                            range),
                                  ),
                                ],
                              )
                            // One column, newest first, under a heading per
                            // month (see EventRow); the days and the rail
                            // scrub through the months.
                            : FeedScrollView(
                                headers: headers,
                                feed: feed,
                                search: (listState.terms, listState.range),
                                itemBuilder: (context, item) => switch (item) {
                                  FeedMonth(
                                    :final month,
                                    :final count,
                                    :final collapsed
                                  ) =>
                                    MonthHeader(
                                      month: month,
                                      count: count,
                                      collapsed: collapsed,
                                      onTap: () => context
                                          .read<ListCubit>()
                                          .toggleMonth(month),
                                    ),
                                  FeedEvent(
                                    :final event,
                                    :final first,
                                    :final last
                                  ) =>
                                    EventRow(
                                      event: event,
                                      first: first,
                                      last: last,
                                      tagColorResolver: (tagName) =>
                                          homeState.allTagsMap[tagName]?.color,
                                      isDateTag: isDateTag,
                                      dotColor: eventColor(event),
                                      onTap: () => showEventDetailSheet(context,
                                          event: event),
                                    ),
                                },
                              ),
                  ),
          ),
        ]);
      });
    });
  }
}

/// "List" or "Timeline": how the results under it are shown.
class _ViewSwitch extends StatelessWidget {
  final bool timeline;

  const _ViewSwitch({required this.timeline});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;

    return SegmentedButton<bool>(
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        ButtonSegment(
            value: false,
            icon: const FaIcon(FontAwesomeIcons.listUl, size: 14),
            label: Text(localization.list_viewList)),
        ButtonSegment(
            value: true,
            icon: const FaIcon(FontAwesomeIcons.chartGantt, size: 14),
            label: Text(localization.list_viewTimeline)),
      ],
      selected: {timeline},
      onSelectionChanged: (_) => context.read<ListCubit>().toggleTimeline(),
    );
  }
}
