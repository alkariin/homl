import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/l10n/app_localizations.dart';

import 'package:homl/components/app_bar_mark.dart';
import 'package:homl/components/button.dart';
import 'package:homl/components/date_field.dart';
import 'package:homl/components/input.dart';
import 'package:homl/components/tag.dart';
import 'package:homl/components/tag_input.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/helpers/app_message.dart';
import 'package:homl/helpers/categories.dart';
import 'package:homl/helpers/category_labels.dart';
import 'package:homl/helpers/colors.dart';
import 'package:homl/helpers/date_tags.dart';
import 'package:homl/helpers/tag_groups.dart';
import 'package:homl/helpers/e2ee.dart';
import 'package:homl/helpers/toast.dart';
import 'package:homl/helpers/event_search.dart' show normalizeTagName;
import 'package:homl/helpers/date_entry.dart';
import 'package:homl/pages/categories/view/category_management.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/insert/bloc/insert_cubit.dart';

/// Edit form for an existing event, pushed from the event detail sheet. It
/// reuses [InsertView] with an [InsertCubit] seeded from the event, so the
/// tag resolution/creation logic stays in one place.
class EditEventPage extends StatefulWidget {
  /// The HomeCubit is passed through the route on purpose: this page lives in
  /// its own navigator route, outside the provider scope of the home page
  /// (see AccountPage for the same convention).
  final HomeCubit homeCubit;
  final Event event;

  const EditEventPage(
      {required this.homeCubit, required this.event, super.key});

  static Route<void> route(HomeCubit homeCubit, Event event) {
    return MaterialPageRoute<void>(
        builder: (_) => EditEventPage(homeCubit: homeCubit, event: event));
  }

  @override
  State<EditEventPage> createState() => _EditEventPageState();
}

class _EditEventPageState extends State<EditEventPage> {
  /// The tag being typed in the form. This route carries its own app bar,
  /// hence its own notifier: the home one is a screen away.
  final ValueNotifier<String?> _typedTag = ValueNotifier(null);

  @override
  void dispose() {
    _typedTag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var localization = AppLocalizations.of(context)!;

    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: widget.homeCubit),
        BlocProvider(
            create: (_) => InsertCubit(widget.homeCubit.eventsRepository,
                widget.homeCubit.tagsRepository,
                editing: widget.event,
                dateCategoryIds:
                    dateCategoryIds(widget.homeCubit.state.categories))),
      ],
      child: Scaffold(
        appBar: AppBar(
          title: Text(localization.list_editEvent),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () {
              Navigator.pop(context);
            },
          ),
          actions: [
            BlocBuilder<HomeCubit, HomeState>(
              builder: (context, home) => BlocBuilder<InsertCubit, InsertState>(
                builder: (context, state) => AppBarMark(
                    tagNames: state.tagNames,
                    typedTag: _typedTag,
                    accentColorOf: home.markAccentFor),
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
        // This route lives outside the home PageView and its sky: a plain
        // background, the event being edited is all there is to look at.
        body: InsertView(typedTag: _typedTag),
      ),
    );
  }
}

class InsertView extends StatefulWidget {
  /// Called after a successful creation (not edits): the home page uses it
  /// to bring the user back to the Search tab. Null in edit mode (the edit
  /// route pops instead).
  final VoidCallback? onCreated;

  /// Reports the tag being typed to the app bar mark of the page holding the
  /// form (see [AppBarMark]).
  final ValueNotifier<String?>? typedTag;

  const InsertView({this.onCreated, this.typedTag, super.key});

  @override
  State<InsertView> createState() => _InsertViewState();
}

class _InsertViewState extends State<InsertView> {
  final TextEditingController _descriptionController = TextEditingController();

  /// Owned here (handed to [TagInput]) so the new-tag panel below can read
  /// and clear the pending tag text.
  final TextEditingController _tagController = TextEditingController();

  /// Name typed in the tag field while no known tag matches it: the panel
  /// under the field offers to create it in a category. Null hides it.
  final ValueNotifier<String?> _newTagName = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    // Prefilled in edit mode, empty on the insert tab.
    _descriptionController.text = context.read<InsertCubit>().state.description;
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _tagController.dispose();
    _newTagName.dispose();
    super.dispose();
  }

  /// Fed by the tag input on every change of the field: the top suggestion
  /// goes to the app bar mark, and "no suggestion at all" is what opens the
  /// new-tag panel — so it never fights the autocomplete dropdown for the
  /// room under the field. A name that is already a tag (its suggestion is
  /// hidden once it is chipped on the event) opens nothing, and neither does
  /// a name reserved for the date tags — the backend would refuse to create
  /// it, so it must not be offered.
  void _onSuggestion(String? tagName) {
    widget.typedTag?.value = tagName;

    final pending = _tagController.text.trim();
    final known = context
        .read<HomeCubit>()
        .state
        .allTagsMap
        .keys
        .any((name) => name.toLowerCase() == pending.toLowerCase());

    // Named as it will be stored ("roadtrip" → "Roadtrip").
    _newTagName.value = pending.isEmpty ||
            tagName != null ||
            known ||
            E2ee().isBlacklistedTag(pending)
        ? null
        : normalizeTagName(pending);
  }

  /// Creates the typed tag in the picked category and chips it on the event,
  /// instead of letting it fall into Others on submit.
  Future<void> _createTagIn(
      BuildContext context, String name, Category category) async {
    final insertCubit = context.read<InsertCubit>();
    final homeCubit = context.read<HomeCubit>();

    final created = await homeCubit.createTag(name, category.id);
    if (created) {
      insertCubit.addTag(name);
      _tagController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    var localization = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();

    return BlocListener<InsertCubit, InsertState>(
      // The navigation and the toasts react to the *transition* into a status
      // or a message, never to any state that happens to carry one: the form
      // keeps emitting while the success is on screen (the description field
      // notifies its text when it loses focus on the way out), and a second
      // run of the edit branch would pop the list route too.
      listenWhen: (previous, current) =>
          previous.status != current.status || previous.modal != current.modal,
      listener: (context, state) {
        final insertCubit = context.read<InsertCubit>();
        if (state.status == InsertStatus.success) {
          if (state.editingEventId != null) {
            // Edit mode: pop back to the list. The messenger is resolved
            // before the pop (the context is gone after it) and the toast
            // shown after it, since the route observer clears the toasts on
            // the way out.
            final messenger = ScaffoldMessenger.of(context);
            Navigator.of(context).pop();
            showToastWith(
                messenger,
                state.savedOffline
                    ? localization.sync_savedOffline
                    : localization.list_eventUpdated);
            return;
          }
          _descriptionController.clear();
          // The keyboard goes away with the form: the list the user lands on
          // has nothing to type into, and the field left focused on this tab
          // would keep it open over the new event.
          FocusManager.instance.primaryFocus?.unfocus();
          showToast(
              context,
              state.savedOffline
                  ? localization.sync_savedOffline
                  : localization.insert_eventCreated);
          // The search tab follows the shared events through the repository
          // changes stream, so no explicit refresh is needed here.
          insertCubit.endModal();
          // Back to the list: the created event is the natural next focus.
          widget.onCreated?.call();
        } else if (state.modal != null) {
          showToast(context, state.modal!.localize(localization),
                  duration: const Duration(seconds: 5))
              .closed
              .then((_) {
            insertCubit.endModal();
          });
        }
      },
      child: BlocBuilder<HomeCubit, HomeState>(builder: (context, homeState) {
        // Printed next to each suggestion, translated like the Categories tab.
        final categoryLabels = {
          for (final category in homeState.categories)
            category.id: localizedCategoryName(category, localization),
        };

        // A free tag not created yet lands in the Others category on submit:
        // its chip already wears that category's grey.
        String? otherCategoryColor;
        for (final category in homeState.categories) {
          if (category.kind == CategoryKind.other) {
            otherCategoryColor = category.color;
            break;
          }
        }

        // The date chips wear the color of the Dates category, like the
        // date tags anywhere else.
        String? dateCategoryColor;
        for (final category in homeState.categories) {
          if (isDateCategory(category)) {
            dateCategoryColor = category.color;
            break;
          }
        }

        return BlocBuilder<InsertCubit, InsertState>(builder: (context, state) {
          final insertCubit = context.read<InsertCubit>();

          Future<void> pickDate() async {
            final picked = await showDatePicker(
              context: context,
              initialDate: state.date,
              firstDate: DateTime(1900),
              lastDate: DateTime(2100),
              // The pencil also reads "18102026": see helpers/date_entry.dart.
              calendarDelegate: const DigitsDateCalendarDelegate(),
            );
            if (picked != null) {
              insertCubit.updateDate(picked);
            }
          }

          // The end picker starts from the end already picked or, on a first
          // pick, from the start day; earlier days are simply not offered.
          // initialDate has to sit inside [firstDate, lastDate] or the dialog
          // asserts — hence the fallback on the start, never "today".
          Future<void> pickEndDate() async {
            final picked = await showDatePicker(
              context: context,
              initialDate: state.endDate ?? state.date,
              firstDate: state.date,
              lastDate: DateTime(2100),
              calendarDelegate: const DigitsDateCalendarDelegate(),
            );
            if (picked != null) {
              insertCubit.updateEndDate(picked);
            }
          }

          // A chip carries the canonical name; a tag stored in another case
          // (an E2EE name sent before the names were normalized) is still
          // the same tag, with the same color.
          TagView? knownTag(String name) =>
              homeState.allTagsMap[name] ??
              homeState.allTagsMap.values
                  .where((tag) => tag.tagName.toLowerCase() == name.toLowerCase())
                  .firstOrNull;

          // Transparent: on the Add tab, the sky shared by the tabs (home
          // page) shows around the card; the edit route has a plain one.
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.homl.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.homl.hairline),
                boxShadow: [
                  BoxShadow(
                    color: context.homl.shadow,
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TagInput(
                    labelText: localization.insert_tagInputLabel,
                    controller: _tagController,
                    // Browsing the categories adds an existing tag to the
                    // event; a name none of them holds opens the panel below.
                    // The Dates category stays out of the sheet: the backend
                    // files the event under its own date tags, derived from
                    // the period picked below, so picking one here would
                    // either be a no-op or fight that derivation.
                    browseLabel: localization.categories_browseTags,
                    onBrowse: () => showTagPickerSheet(
                      context,
                      showDates: false,
                      onTagSelected: (tag) =>
                          context.read<InsertCubit>().addTag(tag.tagName),
                    ),
                    onSuggestionChanged: _onSuggestion,
                    tags: state.tagNames
                        .map((name) => TagChipData(
                            id: knownTag(name)?.id ?? -1,
                            name: name,
                            displayName: localizedTagName(name, locale),
                            color: knownTag(name)?.color ?? otherCategoryColor))
                        .toList(),
                    suggestions: [
                      ...homeState.allTagsMap.values.map((tagView) =>
                          TagChipData(
                              id: tagView.id,
                              name: tagView.tagName,
                              displayName:
                                  localizedTagName(tagView.tagName, locale),
                              color: tagView.color,
                              category: categoryLabels[tagView.idCategory],
                              highlightColor:
                                  homeState.markAccentFor(tagView.tagName))),
                      // A group adds its tags to the event.
                      ...tagGroupSuggestions(homeState.categories),
                    ],
                    onAddTag: (name) =>
                        context.read<InsertCubit>().addTag(name),
                    onRemoveTag: (tag) =>
                        context.read<InsertCubit>().removeTag(tag.name),
                    // The date chips mirror the date tags the event will be
                    // filed under (translated for display, stored in
                    // English): every month the period covers, in its order,
                    // then the years, then Ongoing for an open period. They
                    // are only a reflection — no icon, no action, not
                    // removable: the dates are entered in the fields below.
                    leading: _dateChips(
                        periodDateTagNames(
                            date: state.date,
                            endDate: state.endDate,
                            isOngoing: state.isOngoing),
                        locale,
                        localization,
                        dateCategoryColor),
                  ),
                  ValueListenableBuilder<String?>(
                    valueListenable: _newTagName,
                    builder: (context, name, _) {
                      // The Dates tags are the backend's: it derives them
                      // from the event period, nobody types them. Others is
                      // where Enter files the tag anyway: offering it would
                      // only take a tap to do what the key already does.
                      final categories = homeState.categories
                          .where((category) =>
                              !isDateCategory(category) &&
                              category.kind != CategoryKind.other)
                          .toList();
                      if (name == null || categories.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return _NewTagCategories(
                        name: name,
                        categories: categories,
                        onPicked: (category) =>
                            _createTagIn(context, name, category),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  // One day, a closed period or an open one. "Period" opens
                  // the end picker straight away and only becomes the selected
                  // shape once a day is picked — the selection is derived from
                  // the state — so cancelling leaves the previous shape in
                  // place and the form never rests on "a period without an
                  // end".
                  SegmentedButton<PeriodShape>(
                    showSelectedIcon: false,
                    style:
                        const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: [
                      ButtonSegment(
                          value: PeriodShape.singleDay,
                          label: Text(localization.insert_periodSingleDay)),
                      ButtonSegment(
                          value: PeriodShape.closed,
                          label: Text(localization.insert_periodClosed)),
                      ButtonSegment(
                          value: PeriodShape.ongoing,
                          label: Text(localization.insert_periodOngoing)),
                    ],
                    selected: {state.shape},
                    onSelectionChanged: (selection) {
                      switch (selection.single) {
                        case PeriodShape.singleDay:
                          insertCubit.setSingleDay();
                        case PeriodShape.closed:
                          pickEndDate();
                        case PeriodShape.ongoing:
                          insertCubit.setOngoing();
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  // The dates themselves, written out in full: the day is
                  // not a tag, so the chips above cannot show it. A tap
                  // opens the picker.
                  ...switch (state.shape) {
                    PeriodShape.singleDay => [
                        DateField(
                            label: localization.insert_dateLabel,
                            date: state.date,
                            onTap: pickDate),
                      ],
                    PeriodShape.closed => [
                        DateField(
                            label: localization.insert_dateFromLabel,
                            date: state.date,
                            onTap: pickDate),
                        const SizedBox(height: 12),
                        DateField(
                            label: localization.insert_dateToLabel,
                            date: state.endDate!,
                            onTap: pickEndDate),
                      ],
                    PeriodShape.ongoing => [
                        DateField(
                            label: localization.insert_dateSinceLabel,
                            date: state.date,
                            onTap: pickDate),
                      ],
                  },
                  const SizedBox(height: 22),
                  Input(
                    labelText: localization.insert_descriptionLabel,
                    controller: _descriptionController,
                    // Room for a few sentences before it scrolls, each one
                    // started with a capital by the keyboard.
                    maxLines: 10,
                    minLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (_) => null,
                    onChange: (text) =>
                        context.read<InsertCubit>().updateDescription(text),
                  ),
                  const SizedBox(height: 20),
                  state.status == InsertStatus.submitting
                      ? const Center(child: CircularProgressIndicator())
                      : Button(
                          icon: Icons.check_rounded,
                          text: state.editingEventId != null
                              ? localization.global_save
                              : localization.insert_submit,
                          onPressed: () => context
                              .read<InsertCubit>()
                              .submitEvent(
                                  homeState.categories, homeState.allTagsMap),
                        ),
                ],
              ),
            ),
          );
        });
      }),
    );
  }
}

/// Months shown as chips before the rest fold into a "+ N months" note.
const _shownDateMonths = 3;

/// The chips of the date tags [names] (as `periodDateTagNames` lists them),
/// in front of the tag input: the months in the order the period covers
/// them, the years, then Ongoing. Past [_shownDateMonths] months the others
/// fold into a muted note rather than a chip, so it cannot be mistaken for a
/// tag named "+7".
List<Widget> _dateChips(List<String> names, String locale,
    AppLocalizations localization, String? color) {
  final months = names.where((name) => monthOfTagName(name) != null).toList();
  final others = names.where((name) => monthOfTagName(name) == null);
  final shown = months.take(_shownDateMonths);

  Widget chip(String name) => Tag(
      id: -1, text: localizedTagName(name, locale), color: color, large: true);

  return [
    ...shown.map(chip),
    if (months.length > _shownDateMonths)
      _MoreMonths(
          label: localization.insert_moreMonths(
              months.length - _shownDateMonths)),
    ...others.map(chip),
  ];
}

/// The note standing for the months [_dateChips] does not show: plain muted
/// text, padded to sit on the chips' baseline.
class _MoreMonths extends StatelessWidget {
  final String label;

  const _MoreMonths({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Text(
        label,
        style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: context.homl.ink.withValues(alpha: 0.5)),
      ),
    );
  }
}

/// Panel under the tag input: the categories the typed name can be created
/// in, one tap each. It replaces the dialog the old "#" logo button opened —
/// the choice is offered where the name was typed, and only when no known tag
/// matches it. Others is not among them: ignoring the panel is how a tag gets
/// there, submitting files it under Others, as it always did.
class _NewTagCategories extends StatelessWidget {
  final String name;
  final List<Category> categories;
  final void Function(Category category) onPicked;

  const _NewTagCategories(
      {required this.name, required this.categories, required this.onPicked});

  @override
  Widget build(BuildContext context) {
    var localization = AppLocalizations.of(context)!;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: context.homl.ink.withValues(alpha: 0.03),
        border: Border.all(color: context.homl.hairline),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            localization.insert_newTagCategoryTitle(name),
            style: TextStyle(
                fontSize: 13, color: context.homl.ink.withValues(alpha: 0.6)),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: categories
                .map((category) => _CategoryPill(
                    category: category, onTap: () => onPicked(category)))
                .toList(),
          ),
        ],
      ),
    );
  }
}

/// One category of the panel: its color as a dot, its name, and the whole
/// pill as the target.
class _CategoryPill extends StatelessWidget {
  final Category category;
  final VoidCallback onTap;

  const _CategoryPill({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    var localization = AppLocalizations.of(context)!;
    final base = colorFromHex(category.color);

    return Material(
      color: context.homl.card,
      shape: StadiumBorder(
          side: BorderSide(color: context.homl.ink.withValues(alpha: 0.08))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: base,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: darken(base, .3).withValues(alpha: 0.5), width: 1),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                localizedCategoryName(category, localization),
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: context.homl.ink.withValues(alpha: 0.85)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
