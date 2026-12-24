import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'package:homl/helpers/theme.dart';
import 'package:homl/components/tag.dart';
import 'package:homl/helpers/colors.dart';
import 'package:homl/helpers/event_search.dart' show foldForSearch;

/// Data of a chip displayed by [TagInput]. [id] is -1 when the tag does not
/// exist on the backend yet.
class TagChipData {
  final int id;

  /// Stored name of the tag: what the callbacks report and what the requests
  /// carry, whatever the chip displays.
  final String name;
  final String? color;

  /// Category color tinting the input border and logo while this tag is the
  /// top suggestion; null keeps the default styling (e.g. Others tags).
  final String? highlightColor;

  /// Label shown instead of [name] when they differ — the month date tags are
  /// stored in English and displayed in the app locale (see
  /// helpers/date_tags.dart). The input matches the typed text against both,
  /// so a translated month is searchable under its label too.
  final String? displayName;

  /// Display name of the tag's category, printed next to its suggestion so
  /// the color of the chip is explained; nothing is printed when null.
  final String? category;

  /// Set on a tag group: the stored names of the tags it stands for. Picking
  /// the suggestion adds them instead of the group itself, unless the input
  /// takes groups whole ([TagInput.onAddGroup], the search field, where a
  /// group chip then lists them too). Null on a tag. On a whole category
  /// ([wholeCategory]), its tags.
  final List<String>? members;

  /// Set on a whole category, which only the search field offers
  /// ([TagInput.onAddCategory]): what is printed next to its suggestion ("all
  /// 42 tags").
  final String? wholeCategory;

  /// A search term the events must not match: the chip wears a ban icon.
  final bool excluded;

  const TagChipData(
      {required this.id,
      required this.name,
      this.color,
      this.highlightColor,
      this.displayName,
      this.category,
      this.members,
      this.wholeCategory,
      this.excluded = false});

  String get label => displayName ?? name;

  bool get isCategory => wholeCategory != null;

  bool get isGroup => members != null && !isCategory;
}

/// Shared tag input: a text field with autocomplete on the existing tags and
/// tag groups. Pressing enter (or tapping a suggestion) adds the tag as a
/// chip and clears the field — a group adds its member tags instead, or
/// itself where [onAddGroup] takes it; a tap on a chip removes it.
class TagInput extends StatefulWidget {
  final String labelText;

  /// Chips currently displayed (controlled by the parent).
  final List<TagChipData> tags;

  /// All the known tags, used for the autocomplete, and the tag groups
  /// ([TagChipData.members] set).
  final List<TagChipData> suggestions;

  final void Function(String name) onAddTag;
  final void Function(TagChipData tag)? onRemoveTag;

  /// Takes a picked group whole, by name ("-Family" behind a '-'), instead
  /// of adding its tags one by one: the search field, where a group asks
  /// for one of its tags. Null on the Insert tab, where an event gets them.
  final void Function(String name)? onAddGroup;

  /// Takes a picked category whole, by its stored name ("-Persons" behind a
  /// '-'): the search field. Typing a category's name then also offers its
  /// tags. Null on the Insert tab, where no category is suggested.
  final void Function(String name)? onAddCategory;

  /// Built after a chip, in the same run of the wrap (the "any"/"all" pill
  /// of a group filter); null, or a null result, adds nothing.
  final Widget? Function(TagChipData chip)? chipTrailing;

  /// Rendered before the chips, in the same wrap (e.g. the fixed month/year
  /// date chips of the insert form).
  final List<Widget> leading;

  /// Shows a magnifier in front of the field (the search page).
  final bool showSearchIcon;

  /// Opens the tag picker. Renders the browse button next to the field when
  /// set, nothing when null.
  final VoidCallback? onBrowse;

  /// Tooltip and accessible name of that button.
  final String? browseLabel;

  /// Shown in the empty focused field, under the label.
  final String? hintText;

  /// The search field: a '-' typed in front of a tag excludes it. The
  /// suggestions and the enter key work on what follows the '-', and the
  /// name reported to [onAddTag] keeps it ("-Bob"), as do the names of the
  /// chips it is checked against.
  final bool allowExclusion;

  /// Reports the stored name of the tag being typed — the top suggestion of
  /// the autocomplete, or the first member of a group or of a whole
  /// category, whose color it shares — on every change of the field, and null when it is empty or
  /// nothing matches it. The app bar mark follows it.
  final void Function(String? tagName)? onSuggestionChanged;

  /// Text controller of the field. Owned by the parent when provided (so it
  /// can read or clear the pending text), otherwise the input creates and
  /// disposes its own.
  final TextEditingController? controller;

  const TagInput(
      {required this.labelText,
      required this.tags,
      required this.suggestions,
      required this.onAddTag,
      this.onRemoveTag,
      this.onAddGroup,
      this.onAddCategory,
      this.chipTrailing,
      this.leading = const [],
      this.showSearchIcon = false,
      this.onBrowse,
      this.browseLabel,
      this.hintText,
      this.allowExclusion = false,
      this.onSuggestionChanged,
      this.controller,
      super.key});

  @override
  State<TagInput> createState() => _TagInputState();
}

class _TagInputState extends State<TagInput> {
  /// Side of the buttons next to the field: the height a filled field takes
  /// under the theme's content padding, so they sit flush.
  static const double _buttonSize = 52;

  /// Widest the category name of a suggestion (or the tag list of a group)
  /// may get, so a short chip keeps it near the chip instead of stretching
  /// across the row. Past that, it is cut with an ellipsis.
  static const double _detailMaxWidth = 120;

  /// Room a suggestion's chip always leaves its detail (a few letters and
  /// the ellipsis), and the gap between them.
  static const double _detailMinWidth = 48;
  static const double _detailGap = 12;

  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Registered once, and never during a build: the field notifies from the
    // user's keystrokes and from the deferred clear below.
    _controller.addListener(_reportSuggestion);
  }

  /// Hands the top suggestion to the parent (see [TagInput.onSuggestionChanged]).
  void _reportSuggestion() {
    final report = widget.onSuggestionChanged;
    if (report == null) return;

    // A tag being excluded is no tag the search wears.
    if (_prefixOf(_controller.text).isNotEmpty) {
      report(null);
      return;
    }

    final top = _filterSuggestions(_controller.value).firstOrNull;
    report(top?.members?.first ?? top?.name);
  }

  @override
  void dispose() {
    _controller.removeListener(_reportSuggestion);
    if (widget.controller == null) {
      _controller.dispose();
    }
    _focusNode.dispose();
    super.dispose();
  }

  /// The '-' typed in front of a term to exclude it, when the field allows
  /// it ([TagInput.allowExclusion]); empty otherwise.
  String _prefixOf(String text) =>
      widget.allowExclusion && text.trimLeft().startsWith('-') ? '-' : '';

  /// [text] trimmed, without that prefix.
  String _termOf(String text) {
    final trimmed = text.trim();
    return _prefixOf(trimmed).isEmpty ? trimmed : trimmed.substring(1).trim();
  }

  void _submit(String text) {
    final prefix = _prefixOf(text);
    final trimmed = _termOf(text);
    if (trimmed.isEmpty) return;

    // A typed label that names a known tag is resolved to its stored name, so
    // a French user typing "juillet" adds the "July" date tag instead of
    // creating a second, untranslated tag. A typed group name adds the
    // group's tags.
    final suggestion = _suggestionFor(trimmed);
    if (suggestion != null && suggestion.isGroup) {
      _addGroup(suggestion, prefix);
      return;
    }
    if (suggestion != null && suggestion.isCategory) {
      _addCategory(suggestion, prefix);
      return;
    }
    final name = '$prefix${suggestion?.name ?? trimmed}';
    if (_isChipped(name)) {
      _clearField();
      return;
    }

    widget.onAddTag(name);
    _clearField();
    _focusNode.requestFocus();
  }

  /// Adds the member tags of [group] that are not chipped yet, in the
  /// group's order, each behind [prefix] (an excluded group excludes them
  /// all) — or the group itself, behind [prefix], where [TagInput.onAddGroup]
  /// takes it.
  void _addGroup(TagChipData group, [String prefix = '']) {
    final onAddGroup = widget.onAddGroup;
    if (onAddGroup != null) {
      if (!_isChipped('$prefix${group.name}')) {
        onAddGroup('$prefix${group.name}');
      }
    } else {
      for (final member in group.members!) {
        if (!_isChipped('$prefix$member')) {
          widget.onAddTag('$prefix$member');
        }
      }
    }
    _clearField();
    _focusNode.requestFocus();
  }

  /// Hands [category] over whole, behind [prefix], unless it is chipped.
  void _addCategory(TagChipData category, [String prefix = '']) {
    final name = '$prefix${category.name}';
    if (!_isChipped(name, category: true)) widget.onAddCategory?.call(name);
    _clearField();
    _focusNode.requestFocus();
  }

  /// Clears the field on the next microtask, not synchronously. When [_submit]
  /// runs from RawAutocomplete's onSelected (a tap on a suggestion), the
  /// autocomplete is still inside its `_selecting` guard: a synchronous clear
  /// is swallowed by its controller listener, which leaves its cached options
  /// list non-empty — and the dropdown pops back over the emptied field on the
  /// next focus gain (e.g. coming back from an event's detail sheet), with no
  /// way to dismiss it. Deferring the clear lets the autocomplete finish
  /// selecting first, so it recomputes its options for the empty text and
  /// stays closed.
  void _clearField() {
    scheduleMicrotask(() {
      if (mounted) _controller.clear();
    });
  }

  /// Suggestion whose stored name or displayed label is [text], whatever
  /// its case and accents ("amelie" names "Amélie"), the exact spelling first
  /// when two tags only differ by their accents. A tag wins over a group of
  /// the same name: the group stays one tap away in the dropdown, while
  /// enter never adds more than what was typed. A category comes last, for
  /// the same reason.
  TagChipData? _suggestionFor(String text) {
    final lowered = text.toLowerCase();
    final folded = foldForSearch(text);
    bool spelled(TagChipData suggestion) =>
        suggestion.name.toLowerCase() == lowered ||
        suggestion.label.toLowerCase() == lowered;
    bool named(TagChipData suggestion) =>
        foldForSearch(suggestion.name) == folded ||
        foldForSearch(suggestion.label) == folded;

    final tags = widget.suggestions.where((s) => !s.isGroup && !s.isCategory);
    final groups = widget.suggestions.where((s) => s.isGroup);
    final categories = widget.suggestions.where((s) => s.isCategory);
    return tags.where(spelled).firstOrNull ??
        tags.where(named).firstOrNull ??
        groups.where(spelled).firstOrNull ??
        groups.where(named).firstOrNull ??
        categories.where(spelled).firstOrNull ??
        categories.where(named).firstOrNull;
  }

  /// Whether a chip bears [name]. A category and a tag may share theirs
  /// ("Sport"): each is looked up among its own kind.
  bool _isChipped(String name, {bool category = false}) =>
      widget.tags.any((tag) =>
          tag.isCategory == category &&
          tag.name.toLowerCase() == name.toLowerCase());

  Iterable<TagChipData> _filterSuggestions(TextEditingValue value) {
    final prefix = _prefixOf(value.text);
    final query = foldForSearch(_termOf(value.text));
    if (query.isEmpty) return const Iterable<TagChipData>.empty();

    // Matched on the label as well as the stored name: a translated month tag
    // is reachable by typing it in the app language. Both sides are folded
    // (case and accents, see foldForSearch): "ameli" offers "Amélie", and
    // "fevrier" the February tag.
    // A chipped tag is not offered again, and neither is a group with
    // nothing left to add (all its tags chipped, or none left at all), or
    // already chipped where groups are taken whole.
    final candidates = widget.suggestions.where((suggestion) =>
        (foldForSearch(suggestion.name).contains(query) ||
            foldForSearch(suggestion.label).contains(query)) &&
        (suggestion.isGroup && widget.onAddGroup == null
            ? !suggestion.members!
                .every((member) => _isChipped('$prefix$member'))
            : !_isChipped('$prefix${suggestion.name}',
                category: suggestion.isCategory)));

    // Tags starting with the query come first, so the top suggestion (which
    // also drives the highlight color below) is the most natural completion.
    bool startsWithQuery(TagChipData s) =>
        foldForSearch(s.name).startsWith(query) ||
        foldForSearch(s.label).startsWith(query);

    final starting = candidates.where(startsWithQuery);
    final suggestions = [
      // There are few categories: theirs would drown under the tags.
      ...starting.where((s) => s.isCategory),
      ...starting.where((s) => !s.isCategory),
      ...candidates.where((s) => !startsWithQuery(s)),
    ];
    if (widget.onAddCategory == null) return suggestions;

    // Typing a category's name also lists its tags, last.
    final found = suggestions.toSet();
    return [
      ...suggestions,
      ...widget.suggestions.where((s) =>
          s.category != null &&
          foldForSearch(s.category!).startsWith(query) &&
          !found.contains(s) &&
          !_isChipped('$prefix${s.name}')),
    ];
  }

  /// Color highlighting the field and the logo while the user types: the
  /// category color of the top suggestion, darkened so the pastel presets
  /// stay visible, or null when there is no suggestion or the suggestion
  /// carries no highlight color (Others tags).
  Color? _highlightFor(TextEditingValue value) {
    final suggestions = _filterSuggestions(value);
    final highlightColor =
        suggestions.isEmpty ? null : suggestions.first.highlightColor;
    return highlightColor == null ? null : darken(colorFromHex(highlightColor));
  }

  /// A tonal square next to the field, matching its height: the tag picker
  /// (the same icon as the Categories tab) or the date picker.
  Widget _squareButton(
      {required FaIconData icon,
      required VoidCallback onPressed,
      String? tooltip}) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: FaIcon(icon, size: 20),
      style: IconButton.styleFrom(
        backgroundColor: context.homl.ink.withValues(alpha: 0.06),
        foregroundColor: context.homl.ink,
        padding: EdgeInsets.zero,
        fixedSize: const Size.square(_buttonSize),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.leading.isNotEmpty || widget.tags.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...widget.leading,
              // A simple tap on a chip removes it (the date chips are the
              // [leading] widgets and keep their own onTap)
              ...widget.tags.map((tag) {
                final chip = Tag(
                    id: tag.id,
                    text: tag.label,
                    color: tag.color,
                    excluded: tag.excluded,
                    isGroup: tag.isGroup && !tag.excluded,
                    isCategory: tag.isCategory && !tag.excluded,
                    large: true,
                    onTap: widget.onRemoveTag == null
                        ? null
                        : () => widget.onRemoveTag!(tag),
                    onDeleteTag: widget.onRemoveTag == null
                        ? null
                        : (_) => widget.onRemoveTag!(tag));
                final trailing = widget.chipTrailing?.call(tag);
                if (trailing == null) return chip;
                // One run, one height: the pill never wraps away from its
                // chip, and stands as tall.
                return IntrinsicHeight(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(child: chip),
                      const SizedBox(width: 4),
                      trailing,
                    ],
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 18),
        ],
        Row(
          children: [
            Expanded(
              child: RawAutocomplete<TagChipData>(
                textEditingController: _controller,
                focusNode: _focusNode,
                // The autocomplete writes this into the field before it
                // calls onSelected: it keeps the '-' a pick was made behind,
                // which onSelected then reads back.
                displayStringForOption: (option) =>
                    '${_prefixOf(_controller.text)}${option.label}',
                optionsBuilder: _filterSuggestions,
                onSelected: (option) {
                  // A suggestion picked behind a '-' is excluded too (see
                  // displayStringForOption).
                  final prefix = _prefixOf(_controller.text);
                  option.isGroup
                      ? _addGroup(option, prefix)
                      : option.isCategory
                          ? _addCategory(option, prefix)
                          : _submit('$prefix${option.name}');
                },
                fieldViewBuilder:
                    (context, controller, focusNode, onFieldSubmitted) {
                  return ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, _) {
                      final highlight = _highlightFor(value);
                      // A null border falls back to the theme (borderless
                      // filled field, ink border on focus).
                      final border = highlight == null
                          ? null
                          : OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  BorderSide(color: highlight, width: 1),
                            );
                      final focusedBorder = highlight == null
                          ? null
                          : OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  BorderSide(color: highlight, width: 1.5),
                            );

                      return TextFormField(
                        controller: controller,
                        focusNode: focusNode,
                        textInputAction: TextInputAction.done,
                        // A tap anywhere else (the title, between the cards)
                        // puts the keyboard away and gives the screen back;
                        // mobile platforms keep the focus by default. The
                        // suggestions belong to the field's tap region, so
                        // picking one is not "elsewhere".
                        onTapOutside: (_) => focusNode.unfocus(),
                        decoration: InputDecoration(
                          labelText: widget.labelText,
                          hintText: widget.hintText,
                          enabledBorder: border,
                          focusedBorder: focusedBorder,
                          // FaIcon is a bare glyph (the Icon widget minus
                          // its SizedBox and Center): handed the 48 px slot
                          // of the prefix it would paint in its top-left
                          // corner, so it is centered by hand.
                          prefixIcon: widget.showSearchIcon
                              ? Center(
                                  widthFactor: 1,
                                  heightFactor: 1,
                                  child: FaIcon(
                                      FontAwesomeIcons.magnifyingGlass,
                                      size: 18,
                                      color: context.homl.ink
                                          .withValues(alpha: 0.45)),
                                )
                              : null,
                          suffixIcon: value.text.isEmpty
                              ? const SizedBox.shrink()
                              : IconButton(
                                  icon: FaIcon(
                                      FontAwesomeIcons.solidCircleXmark,
                                      size: 18,
                                      color: context.homl.ink
                                          .withValues(alpha: 0.35)),
                                  onPressed: controller.clear,
                                ),
                        ),
                        onFieldSubmitted: _submit,
                      );
                    },
                  );
                },
                optionsViewBuilder: (context, onSelected, options) {
                  return Align(
                    alignment: Alignment.topLeft,
                    child: Material(
                      elevation: 6,
                      color: context.homl.card,
                      shadowColor: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(maxHeight: 200, maxWidth: 300),
                        child: ListView.builder(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: options.length,
                          itemBuilder: (context, index) {
                            final option = options.elementAt(index);
                            // The suggestion is the chip it would become,
                            // with its category named on the right: the
                            // color of the chip, the border and the app bar
                            // mark then explain themselves. A group lists
                            // the tags it adds there instead.
                            final detail = option.isGroup
                                ? option.members!.join(', ')
                                : option.wholeCategory ?? option.category;
                            //
                            // The chip comes first: it takes the room it
                            // needs and the detail makes do with the rest.
                            // The dropdown is only as wide as the field, so
                            // a detail laid out first (a group's member list
                            // always fills its slot) used to squeeze the
                            // chip down to its icon on a narrow phone.
                            return ListTile(
                              dense: true,
                              contentPadding:
                                  const EdgeInsets.fromLTRB(12, 0, 14, 0),
                              title: LayoutBuilder(
                                builder: (context, constraints) => Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                          maxWidth: detail == null
                                              ? constraints.maxWidth
                                              : constraints.maxWidth -
                                                  _detailMinWidth -
                                                  _detailGap),
                                      child: Tag(
                                          id: option.id,
                                          text: option.label,
                                          color: option.color,
                                          isGroup: option.isGroup,
                                          isCategory: option.isCategory),
                                    ),
                                    if (detail != null) ...[
                                      const SizedBox(width: _detailGap),
                                      Flexible(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                              maxWidth: _detailMaxWidth),
                                          child: Text(
                                            detail,
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.end,
                                            style: TextStyle(
                                                fontSize: 12.5,
                                                color: context.homl.ink
                                                    .withValues(alpha: 0.45)),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              onTap: () => onSelected(option),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (widget.onBrowse != null) ...[
              const SizedBox(width: 10),
              _squareButton(
                  icon: FontAwesomeIcons.tags,
                  onPressed: widget.onBrowse!,
                  tooltip: widget.browseLabel),
            ],
          ],
        ),
      ],
    );
  }
}
