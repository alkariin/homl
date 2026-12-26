import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:homl/components/tag.dart' as components;
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/settings.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/data/models/tag_group.dart';
import 'package:homl/data/repositories/categories.repository.dart';
import 'package:homl/data/sync/offline_writes.dart';
import 'package:homl/data/repositories/events.repository.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/data/repositories/tags.repository.dart';
import 'package:homl/helpers/app_message.dart';
import 'package:homl/helpers/localizations.dart';
import 'package:homl/helpers/tag_groups.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/categories/categories.dart';
import 'package:homl/pages/categories/view/category_management.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';

class MockEventsRepository extends Mock implements EventsRepository {}

class MockCategoriesRepository extends Mock implements CategoriesRepository {}

class MockTagsRepository extends Mock implements TagsRepository {}

class MockSettingsRepository extends Mock implements SettingsRepository {}

/// Persons holds Alice (alias Ali), Bob and Carol, and a Family group of
/// Alice and Bob; Work has no tag yet; Others holds Fondue.
final categories = [
  Category(
      id: 1,
      category: 'Persons',
      color: '#60ccff',
      isLocked: false,
      kind: CategoryKind.person,
      tags: [
        Tag(id: 10, tag: 'Alice', idCategory: 1),
        Tag(id: 11, tag: 'Ali', idCategory: 1, idParentTag: 10),
        Tag(id: 12, tag: 'Bob', idCategory: 1),
        Tag(id: 13, tag: 'Carol', idCategory: 1),
      ],
      groups: [
        TagGroup(id: 5, name: 'Family', members: [10, 12])
      ]),
  Category(
      id: 2,
      category: 'Work',
      color: '#f28b82',
      isLocked: false,
      kind: CategoryKind.custom,
      tags: []),
  Category(
      id: 3,
      category: 'Others',
      color: '#999999',
      isLocked: true,
      kind: CategoryKind.other,
      tags: [Tag(id: 20, tag: 'Fondue', idCategory: 3)]),
];

void main() {
  late MockCategoriesRepository categoriesRepository;
  late MockEventsRepository eventsRepository;
  late MockSettingsRepository settingsRepository;
  late HomeCubit cubit;

  /// Starts over with [categories] in place of the shared ones.
  Future<void> useCategories(List<Category> categories) async {
    when(() => categoriesRepository.getCachedCategories())
        .thenAnswer((_) async => categories);
    when(() => categoriesRepository.getCategories())
        .thenAnswer((_) async => categories);
    await cubit.close();
    cubit = HomeCubit(settingsRepository, eventsRepository,
        categoriesRepository, MockTagsRepository(), 'user');
  }

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    eventsRepository = MockEventsRepository();
    settingsRepository = MockSettingsRepository();
    categoriesRepository = MockCategoriesRepository();

    when(() => settingsRepository.settingsStream)
        .thenAnswer((_) => const Stream<Settings>.empty());
    when(() => eventsRepository.changes)
        .thenAnswer((_) => const Stream<void>.empty());
    when(() => eventsRepository.getCachedEvents()).thenAnswer((_) async => []);
    when(() => eventsRepository.getEvents()).thenAnswer((_) async => []);
    when(() => categoriesRepository.getCachedCategories())
        .thenAnswer((_) async => categories);
    when(() => categoriesRepository.getCategories())
        .thenAnswer((_) async => categories);
    when(() => categoriesRepository.createTagGroup(any(), any(), any()))
        .thenAnswer((_) async => 6);
    when(() => categoriesRepository.updateTagGroup(any(), any(), any()))
        .thenAnswer((_) async => WriteOutcome.sent);
    when(() => categoriesRepository.deleteTagGroup(any()))
        .thenAnswer((_) async => WriteOutcome.sent);

    cubit = HomeCubit(settingsRepository, eventsRepository,
        categoriesRepository, MockTagsRepository(), 'user');
  });

  tearDown(() => cubit.close());

  Widget wrap({Widget? body}) {
    return MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: BlocProvider.value(
          value: cubit,
          child: Scaffold(body: body ?? CategoriesPage(onShowEvents: (_) {}))),
    );
  }

  Future<void> openPersons(WidgetTester tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Persons'));
    await tester.pumpAndSettle();
  }

  TextButton saveButton(WidgetTester tester) =>
      tester.widget<TextButton>(find.widgetWithText(TextButton, 'Save'));

  test('the member names follow the category, a deleted tag left out', () {
    final persons = categories.first;

    expect(
        tagGroupMemberNames(persons, persons.groups.first), ['Alice', 'Bob']);
    expect(
        tagGroupMemberNames(
            persons, TagGroup(id: 9, name: 'Gone', members: [12, 99])),
        ['Bob']);

    final suggestions = tagGroupSuggestions(categories);
    expect(suggestions, hasLength(1));
    expect(suggestions.single.name, 'Family');
    expect(suggestions.single.members, ['Alice', 'Bob']);
    expect(suggestions.single.highlightColor, '#60ccff');
  });

  test('the tags are filed by group, then those of no group', () {
    final persons = Category(
        id: 1,
        category: 'Persons',
        color: '#60ccff',
        isLocked: false,
        tags: [
          Tag(id: 10, tag: 'Alice', idCategory: 1),
          Tag(id: 11, tag: 'Ali', idCategory: 1, idParentTag: 10),
          Tag(id: 12, tag: 'Bob', idCategory: 1),
          Tag(id: 13, tag: 'Carol', idCategory: 1),
          Tag(id: 14, tag: 'Dan', idCategory: 1),
        ],
        groups: [
          // Members in any order, a deleted tag among them.
          TagGroup(id: 5, name: 'Family', members: [12, 10, 99]),
          TagGroup(id: 6, name: 'Climbing', members: [12, 13]),
          TagGroup(id: 7, name: 'Gone', members: []),
        ]);

    List<String> named(List<TagSection> sections) => [
          for (final section in sections)
            '${section.group?.name ?? '-'}: '
                '${section.tags.map((tag) => tag.tag).join(', ')}'
        ];

    expect(named(tagSections(persons)), [
      'Family: Alice, Bob',
      // Bob is in two groups: listed in both.
      'Climbing: Bob, Carol',
      'Gone: ',
      '-: Dan',
    ]);
    expect(named(tagSections(persons, hidden: {12, 14})), [
      'Family: Alice',
      'Climbing: Carol',
      'Gone: ',
    ]);
  });

  testWidgets('a category with groups lists its tags group by group',
      (tester) async {
    await openPersons(tester);

    expect(find.text('Family'), findsOneWidget);
    expect(find.text('3 tags, 1 group'), findsOneWidget);
    expect(find.text('No group'), findsOneWidget);
    for (final name in ['Alice', 'Bob', 'Carol']) {
      expect(find.widgetWithText(components.Tag, name), findsOneWidget);
    }
    // Under its group, Alice comes before the heading of the tags of no
    // group, which holds Carol.
    expect(tester.getTopLeft(find.text('Alice')).dy,
        lessThan(tester.getTopLeft(find.text('No group')).dy));
    expect(tester.getTopLeft(find.text('Carol')).dy,
        greaterThan(tester.getTopLeft(find.text('No group')).dy));

    // A tap on a heading folds its section, a second one unfolds it.
    await tester.tap(find.text('No group'));
    await tester.pumpAndSettle();
    expect(find.text('Carol'), findsNothing);
    expect(find.text('Alice'), findsOneWidget);
    await tester.tap(find.text('No group'));
    await tester.pumpAndSettle();
    expect(find.text('Carol'), findsOneWidget);
  });

  testWidgets('a category without groups keeps its tags side by side',
      (tester) async {
    final flat = [
      Category(
          id: 1,
          category: 'Persons',
          color: '#60ccff',
          isLocked: false,
          kind: CategoryKind.person,
          tags: [Tag(id: 10, tag: 'Alice', idCategory: 1)]),
    ];
    await useCategories(flat);

    await openPersons(tester);

    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('No group'), findsNothing);
  });

  group('the groups of a tag, in its sheet', () {
    Future<void> openSheet(WidgetTester tester, String name) async {
      await openPersons(tester);
      await tester.tap(find.widgetWithText(components.Tag, name));
      await tester.pumpAndSettle();
    }

    FilterChip chipOf(WidgetTester tester, String group) =>
        tester.widget<FilterChip>(find.widgetWithText(FilterChip, group));

    testWidgets('a tap puts the tag in a group', (tester) async {
      await openSheet(tester, 'Carol');

      expect(chipOf(tester, 'Family').selected, isFalse);
      await tester.tap(find.widgetWithText(FilterChip, 'Family'));
      await tester.pumpAndSettle();

      // The whole member list, in the category's order.
      verify(() =>
              categoriesRepository.updateTagGroup(5, 'Family', [10, 12, 13]))
          .called(1);
    });

    testWidgets('a tap takes it out', (tester) async {
      await openSheet(tester, 'Bob');

      expect(chipOf(tester, 'Family').selected, isTrue);
      await tester.tap(find.widgetWithText(FilterChip, 'Family'));
      await tester.pumpAndSettle();

      verify(() => categoriesRepository.updateTagGroup(5, 'Family', [10]))
          .called(1);
    });

    testWidgets('taking out the last tag deletes the group, after asking',
        (tester) async {
      final alone = [
        Category(
            id: 1,
            category: 'Persons',
            color: '#60ccff',
            isLocked: false,
            kind: CategoryKind.person,
            tags: [
              Tag(id: 10, tag: 'Alice', idCategory: 1),
              Tag(id: 12, tag: 'Bob', idCategory: 1),
            ],
            groups: [
              TagGroup(id: 5, name: 'Family', members: [12])
            ]),
      ];
      await useCategories(alone);

      await openSheet(tester, 'Bob');
      await tester.tap(find.widgetWithText(FilterChip, 'Family'));
      await tester.pumpAndSettle();

      expect(find.text('Delete "Family"?'), findsOneWidget);
      expect(
          find.text(
              'Bob is the last tag of this group: taking it out deletes the group.'),
          findsOneWidget);
      verifyNever(
          () => categoriesRepository.updateTagGroup(any(), any(), any()));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      verify(() => categoriesRepository.deleteTagGroup(5)).called(1);
    });

    testWidgets('a new group starts with the tag ticked', (tester) async {
      await openSheet(tester, 'Carol');
      await tester.tap(find.widgetWithText(ActionChip, 'New group'));
      await tester.pumpAndSettle();

      expect(chipOf(tester, 'Carol').selected, isTrue);
      expect(chipOf(tester, 'Alice').selected, isFalse);
      await tester.enterText(find.byType(TextField).last, 'Climbing');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      verify(() => categoriesRepository.createTagGroup('Climbing', 1, [13]))
          .called(1);
    });
  });

  testWidgets('a category without tags offers no new group', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();

    expect(find.text('New tag'), findsOneWidget);
    expect(find.text('New group'), findsNothing);
  });

  testWidgets('a new group needs a free name and at least one tag',
      (tester) async {
    await openPersons(tester);
    await tester.tap(find.text('New group'));
    await tester.pumpAndSettle();

    expect(saveButton(tester).onPressed, isNull);

    // A tag name of another category is taken: typed in the same field, the
    // two would clash.
    await tester.enterText(find.byType(TextField).last, 'fondue');
    await tester.tap(find.widgetWithText(FilterChip, 'Bob'));
    await tester.pumpAndSettle();
    expect(
        find.text('A tag or a group already has this name.'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    // So is a date name.
    await tester.enterText(find.byType(TextField).last, 'july');
    await tester.pumpAndSettle();
    expect(find.text('This name is reserved for the dates.'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await tester.enterText(find.byType(TextField).last, 'Siblings');
    await tester.pumpAndSettle();
    expect(saveButton(tester).onPressed, isNotNull);

    // Only main tags are offered: the synonym Ali stands for Alice.
    expect(find.widgetWithText(FilterChip, 'Ali'), findsNothing);
    await tester.tap(find.widgetWithText(FilterChip, 'Carol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Members in the category's order, whatever the order of the taps.
    verify(() => categoriesRepository.createTagGroup('Siblings', 1, [12, 13]))
        .called(1);
  });

  testWidgets('a group is edited from its menu, prefilled', (tester) async {
    await openPersons(tester);
    await tester.tap(find.byTooltip('Family'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit group'));
    await tester.pumpAndSettle();

    // Its own name is not taken.
    expect(find.text('A tag or a group already has this name.'), findsNothing);
    expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Alice'))
            .selected,
        isTrue);

    await tester.tap(find.widgetWithText(FilterChip, 'Alice'));
    await tester.tap(find.widgetWithText(FilterChip, 'Carol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    verify(() => categoriesRepository.updateTagGroup(5, 'Family', [12, 13]))
        .called(1);
  });

  testWidgets('deleting a group asks first', (tester) async {
    await openPersons(tester);
    await tester.tap(find.byTooltip('Family'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete group'));
    await tester.pumpAndSettle();

    expect(find.text('Delete "Family"?'), findsOneWidget);
    expect(find.text('Only the group goes: its tags and their events stay.'),
        findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    verify(() => categoriesRepository.deleteTagGroup(5)).called(1);
  });

  testWidgets('the picker hands over the tags of a tapped group',
      (tester) async {
    final picked = <String>[];
    await tester.pumpWidget(wrap(
        body: Builder(
            builder: (context) => TextButton(
                onPressed: () => showTagPickerSheet(context,
                    onTagSelected: (tag) => picked.add(tag.tagName)),
                child: const Text('Browse')))));
    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Persons'));
    await tester.pumpAndSettle();

    expect(find.text('New group'), findsNothing);
    // The sheet is short: scroll down to the group.
    await tester.ensureVisible(find.widgetWithText(components.Tag, 'Family'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(components.Tag, 'Family'));
    await tester.pumpAndSettle();

    expect(picked, ['Alice', 'Bob']);
    // One pop for the whole group: the page under the sheet is still there.
    expect(find.text('Browse'), findsOneWidget);
  });

  test('a group name taken in the category is said', () async {
    when(() => categoriesRepository.createTagGroup(any(), any(), any()))
        .thenThrow(TagGroupNameConflictFailure());

    await cubit.createTagGroup('Family', 1, [10]);

    expect(cubit.state.modal, AppMessage.tagGroupNameConflict);
  });

  test('a group change waiting for the server is said to be saved', () async {
    when(() => categoriesRepository.updateTagGroup(any(), any(), any()))
        .thenAnswer((_) async => WriteOutcome.queued);

    await cubit.updateTagGroup(5, 'Family', [-1]);

    expect(cubit.state.modal, AppMessage.savedOffline);
  });

  test('a group created offline is said to be saved', () async {
    when(() => categoriesRepository.createTagGroup(any(), any(), any()))
        .thenAnswer((_) async => -4);

    await cubit.createTagGroup('Family', 1, [10]);

    expect(cubit.state.modal, AppMessage.savedOffline);
  });
}
