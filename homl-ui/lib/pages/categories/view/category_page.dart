import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'package:homl/components/filter_field.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/data/models/tag_group.dart';
import 'package:homl/helpers/category_labels.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/tag_groups.dart';
import 'package:homl/helpers/tag_usage.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/categories/view/category_management.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';

/// Opens the page of [category], its tags in the order last picked on this
/// device. [onShowEvents] is called once the page is closed.
Future<void> openCategoryPage(BuildContext context, Category category,
    {required void Function(Category category) onShowEvents}) async {
  final homeCubit = context.read<HomeCubit>();
  final sort = await loadTagSort();
  // Another tap may have opened a page meanwhile.
  if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;

  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => BlocProvider.value(
      value: homeCubit,
      child: CategoryPage(
          category: category, sort: sort, onShowEvents: onShowEvents),
    ),
  ));
}

/// A category opened from its tile: its name in its color with how many tags
/// and groups it holds, a button leading to its events, then its tags, filed
/// by group once it has one. The "⋮" edits or deletes it, the bar at the
/// bottom adds a tag or a group. Dates, and the name of the locked Others,
/// are read-only.
class CategoryPage extends StatefulWidget {
  final Category category;
  final TagSort sort;
  final void Function(Category category) onShowEvents;

  const CategoryPage(
      {required this.category,
      required this.sort,
      required this.onShowEvents,
      super.key});

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  /// How far the page scrolls before its title has left the screen.
  static const double _titleHeight = 40;

  final ScrollController _controller = ScrollController();

  /// The title is out of sight: the bar shows the name instead.
  final ValueNotifier<bool> _titleGone = ValueNotifier(false);

  /// The category as last seen: what shows while the page closes on a
  /// category that is gone.
  late Category _category = widget.category;
  late TagSort _sort = widget.sort;
  String _query = '';

  /// The sections folded (a tap on their heading), by group id; null stands
  /// for "No group". Kept while the page is open.
  final Set<int?> _folded = {};

  @override
  void initState() {
    super.initState();
    _controller.addListener(
        () => _titleGone.value = _controller.offset > _titleHeight);
  }

  @override
  void dispose() {
    _controller.dispose();
    _titleGone.dispose();
    super.dispose();
  }

  Category? _find(HomeState state) {
    final id = _category.id;
    return state.categories
            .where((category) => category.id == id)
            .firstOrNull ??
        // Created offline: the server gives it an id of its own once the
        // change is sent, the name stays.
        (id < 0
            ? state.categories
                .where((category) => category.category == _category.category)
                .firstOrNull
            : null);
  }

  void _pickSort(TagSort sort) {
    setState(() => _sort = sort);
    unawaited(saveTagSort(sort));
  }

  void _edit(Category category) {
    final localization = AppLocalizations.of(context)!;
    final homeCubit = context.read<HomeCubit>();
    categoryDialog(
      context,
      title: localization.categories_editCategory,
      initialName: localizedCategoryName(category, localization),
      initialColor: category.color,
      onSubmit: (name, color) =>
          homeCubit.updateCategory(category.id, name, color),
    );
  }

  void _showEvents(Category category) {
    Navigator.pop(context);
    widget.onShowEvents(category);
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;

    return BlocConsumer<HomeCubit, HomeState>(
      // Gone (deleted here or on another device): close the page, and what
      // it opened over itself.
      listenWhen: (previous, current) =>
          _find(previous) != null && _find(current) == null,
      listener: (context, _) {
        final route = ModalRoute.of(context);
        if (route == null || !route.isActive) return;
        Navigator.of(context)
          ..popUntil((other) => other == route)
          ..pop();
      },
      builder: (context, state) {
        final category = _category = _find(state) ?? _category;
        final canManage = canManageTags(category, state.categories);
        final ground = categoryGround(context, category.color);
        final name = localizedCategoryName(category, localization);
        // The field goes with the last tag, and what was typed with it.
        if (category.tags.isEmpty && category.groups.isEmpty) _query = '';

        return Scaffold(
          appBar: AppBar(
            backgroundColor: ground,
            shape: const Border(),
            title: ValueListenableBuilder<bool>(
              valueListenable: _titleGone,
              builder: (context, gone, child) => ExcludeSemantics(
                excluding: !gone,
                child: AnimatedOpacity(
                  opacity: gone ? 1 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: child,
                ),
              ),
              child: Text(name),
            ),
            actions: [
              if (!category.isLocked)
                _ActionsMenu(
                  tooltip: localization.categories_actions,
                  editLabel: localization.categories_editCategory,
                  deleteLabel: localization.global_delete,
                  onEdit: () => _edit(category),
                  onDelete: () => deleteCategoryDialog(context, category),
                ),
              const SizedBox(width: 4),
            ],
          ),
          // The header and the field are slivers of their own: in the lazy
          // list, the field would lose its text once scrolled away.
          body: CustomScrollView(
            controller: _controller,
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  category: category,
                  name: name,
                  events: _eventCount(state, category),
                  onShowEvents: () => _showEvents(category),
                ),
              ),
              if (category.tags.isNotEmpty || category.groups.isNotEmpty) ...[
                SliverToBoxAdapter(child: _tools(category, name)),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 24),
                  sliver: SliverList.list(
                      children: _tags(context, state, category, canManage)),
                ),
              ],
            ],
          ),
          bottomNavigationBar: canManage ? _AddBar(category: category) : null,
        );
      },
    );
  }

  /// How many events the Search tab finds for the whole category; 0 for
  /// Dates, which every event is filed under.
  static int _eventCount(HomeState state, Category category) =>
      isDateCategory(category)
          ? 0
          : searchEvents(state.events, state.categories,
                  terms: [SearchTerm(category.category, category: true)],
                  today: DateTime.now())
              .length;

  /// The field finding a tag of the category, and the order of the tags.
  /// The date tags keep their reading order (Ongoing, months, years).
  Widget _tools(Category category, String name) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: FilterField(
              hintText:
                  AppLocalizations.of(context)!.categories_findTagIn(name),
              onChanged: (query) => setState(() => _query = query.trim()),
            ),
          ),
          if (!isDateCategory(category)) ...[
            const SizedBox(width: 10),
            _SortButton(sort: _sort, onPicked: _pickSort),
          ],
        ],
      ),
    );
  }

  List<Widget> _tags(BuildContext context, HomeState state, Category category,
      bool canManage) {
    final localization = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final mainTags = [
      for (final tag in category.tags)
        if (tag.idParentTag == null) tag
    ];

    final isDates = isDateCategory(category);
    final counts = tagEventCounts(state.events);
    List<Tag> sorted(List<Tag> tags) => isDates
        ? tags
        : sortedTags(tags, _sort, counts: counts, locale: locale);

    final isFiltering = _query.isNotEmpty;
    final found = isFiltering
        ? tagsMatching(category, _query, locale)
        : {for (final tag in mainTags) tag.id};
    final sections = category.groups.isEmpty
        ? [
            TagSection(null, [
              for (final tag in mainTags)
                if (found.contains(tag.id)) tag
            ])
          ]
        : tagSections(category, hidden: {
            for (final tag in mainTags)
              if (!found.contains(tag.id)) tag.id
          });
    // A group left without tags is still there to edit or delete.
    final shown = [
      for (final section in sections)
        if (section.tags.isNotEmpty || !isFiltering) section
    ];

    return [
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: Text(localization.categories_noTagFound,
              textAlign: TextAlign.center),
        ),
      for (final section in shown) ...[
        if (category.groups.isNotEmpty)
          _SectionHeading(
            category: category,
            section: section,
            // What is typed is looked for in the folded sections too.
            folded: !isFiltering && _folded.contains(section.group?.id),
            canManage: canManage,
            onToggle: isFiltering || section.tags.isEmpty
                ? null
                : () => setState(() {
                      final id = section.group?.id;
                      if (!_folded.remove(id)) _folded.add(id);
                    }),
          )
        else
          const SizedBox(height: 8),
        if (isFiltering || !_folded.contains(section.group?.id))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final tag in sorted(section.tags))
                  ManagedTagChip(
                      category: category, tag: tag, canManage: canManage),
              ],
            ),
          ),
      ],
    ];
  }
}

/// The top of the page, on the category's color: the name in full, what it
/// holds, and the way to its events when it has some.
class _Header extends StatelessWidget {
  final Category category;
  final String name;
  final int events;
  final VoidCallback onShowEvents;

  const _Header(
      {required this.category,
      required this.name,
      required this.events,
      required this.onShowEvents});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final tags = category.tags.where((tag) => tag.idParentTag == null).length;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
      decoration: BoxDecoration(
        color: categoryGround(context, category.color),
        border: Border(
            bottom: BorderSide(color: categoryEdge(context, category.color))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              name,
              style: const TextStyle(
                  fontSize: 28, height: 1.2, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              localization.categories_tagCount(tags),
              if (category.groups.isNotEmpty)
                localization.categories_groupCount(category.groups.length),
            ].join(', '),
            style: TextStyle(
                fontSize: 14, color: context.homl.ink.withValues(alpha: 0.72)),
          ),
          if (events > 0) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onShowEvents,
              style: FilledButton.styleFrom(
                backgroundColor: context.homl.ink,
                foregroundColor: context.homl.card,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(
                    fontFamily: 'Encode Sans',
                    fontSize: 15,
                    fontWeight: FontWeight.w600),
              ),
              icon: FaIcon(FontAwesomeIcons.magnifyingGlass,
                  size: 15, color: context.homl.card),
              label: Text(localization.categories_showEvents(events)),
            ),
          ],
        ],
      ),
    );
  }
}

/// A tonal square next to the field, matching its height: the order of the
/// tags.
class _SortButton extends StatelessWidget {
  final TagSort sort;
  final void Function(TagSort sort) onPicked;

  const _SortButton({required this.sort, required this.onPicked});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;

    return Material(
      color: context.homl.ink.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<TagSort>(
        tooltip: localization.categories_sort,
        initialValue: sort,
        onSelected: onPicked,
        itemBuilder: (_) => [
          for (final (value, label) in [
            (TagSort.usage, localization.categories_sortUsage),
            (TagSort.name, localization.categories_sortName),
          ])
            CheckedPopupMenuItem(
                value: value, checked: value == sort, child: Text(label)),
        ],
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: FaIcon(FontAwesomeIcons.arrowDownWideShort,
                size: 18, color: context.homl.ink),
          ),
        ),
      ),
    );
  }
}

/// Heading of a section: the group and how many of its tags are listed, or
/// "No group". A tap folds the section (null [onToggle]: nothing to fold);
/// the group's "⋮" edits or deletes it.
class _SectionHeading extends StatelessWidget {
  final Category category;
  final TagSection section;
  final bool folded;
  final bool canManage;
  final VoidCallback? onToggle;

  const _SectionHeading(
      {required this.category,
      required this.section,
      required this.folded,
      required this.canManage,
      required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final quiet = context.homl.ink.withValues(alpha: 0.6);
    final TagGroup? group = section.group;

    return Semantics(
      header: true,
      expanded: onToggle == null ? null : !folded,
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                if (group != null) ...[
                  FaIcon(FontAwesomeIcons.layerGroup, size: 14, color: quiet),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          group?.name ?? localization.categories_ungrouped,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        section.tags.isEmpty
                            ? localization.categories_groupEmpty
                            : '${section.tags.length}',
                        style: TextStyle(fontSize: 13, color: quiet),
                      ),
                    ],
                  ),
                ),
                if (group != null && canManage)
                  _ActionsMenu(
                    tooltip: group.name,
                    editLabel: localization.categories_editGroup,
                    deleteLabel: localization.categories_deleteGroup,
                    onEdit: () => tagGroupDialog(context,
                        category: category, group: group),
                    onDelete: () => deleteGroupDialog(context, group),
                  ),
                if (onToggle != null)
                  AnimatedRotation(
                    turns: folded ? -0.25 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.expand_more, size: 20, color: quiet),
                  ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The "⋮" of the category or of a group: edit, delete.
class _ActionsMenu extends StatelessWidget {
  final String tooltip;
  final String editLabel;
  final String deleteLabel;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ActionsMenu(
      {required this.tooltip,
      required this.editLabel,
      required this.deleteLabel,
      required this.onEdit,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final ink = context.homl.ink.withValues(alpha: 0.6);
    final red = Colors.red.shade400;

    PopupMenuItem<VoidCallback> item(
            VoidCallback action, FaIconData icon, String label, Color color,
            [TextStyle? style]) =>
        PopupMenuItem(
          value: action,
          child: Row(
            children: [
              FaIcon(icon, size: 14, color: color),
              const SizedBox(width: 12),
              Flexible(child: Text(label, style: style)),
            ],
          ),
        );

    return PopupMenuButton<VoidCallback>(
      tooltip: tooltip,
      icon: FaIcon(FontAwesomeIcons.ellipsisVertical, size: 15, color: ink),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        item(onEdit, FontAwesomeIcons.pen, editLabel, ink),
        item(onDelete, FontAwesomeIcons.trash, deleteLabel, red,
            TextStyle(color: red)),
      ],
    );
  }
}

/// The bar at the bottom of the page: a new tag, a new group.
class _AddBar extends StatelessWidget {
  final Category category;

  const _AddBar({required this.category});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final homeCubit = context.read<HomeCubit>();

    Widget button(String label, VoidCallback onPressed) => Expanded(
          child: OutlinedButton.icon(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: context.homl.ink,
              minimumSize: const Size.fromHeight(48),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              side: BorderSide(color: context.homl.ink.withValues(alpha: 0.14)),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                  fontFamily: 'Encode Sans',
                  fontSize: 14,
                  fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Icons.add, size: 18),
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.homl.card,
        border: Border(top: BorderSide(color: context.homl.rule, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              button(
                localization.categories_newTag,
                () => nameDialog(
                  context,
                  title: localization.categories_newTag,
                  label: localization.categories_categoryName,
                  onSubmit: (name) => homeCubit.createTag(name, category.id),
                ),
              ),
              // A group needs tags to hold.
              if (category.tags.isNotEmpty) ...[
                const SizedBox(width: 10),
                button(localization.categories_newGroup,
                    () => tagGroupDialog(context, category: category)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
