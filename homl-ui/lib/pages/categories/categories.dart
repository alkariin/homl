import 'dart:async';
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homl/l10n/app_localizations.dart';

import 'package:homl/components/filter_field.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/tag.dart';
import 'package:homl/helpers/category_labels.dart';
import 'package:homl/helpers/colors.dart';
import 'package:homl/helpers/date_tags.dart';
import 'package:homl/helpers/event_search.dart';
import 'package:homl/helpers/tag_usage.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/pages/categories/view/category_management.dart';
import 'package:homl/pages/categories/view/category_page.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';

/// Categories tab: the categories as low tiles in their color, two in a row
/// on a phone, each with its most used tags. A tap opens the category's page
/// ([CategoryPage]), which manages it. The field above finds a tag in any of
/// them: while something is typed, the tags found take the tiles' place.
class CategoriesPage extends StatefulWidget {
  /// "Show the events" on a category's page: searches it in the Search tab.
  final void Function(Category category) onShowEvents;

  const CategoriesPage({required this.onShowEvents, super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  static const double _gap = 10;

  /// Two tiles in a row on a phone, more on a wider screen.
  static const double _tileMaxWidth = 260;

  String _query = '';

  void _open(Category category) => unawaited(
      openCategoryPage(context, category, onShowEvents: widget.onShowEvents));

  void _create() {
    final homeCubit = context.read<HomeCubit>();
    categoryDialog(
      context,
      title: AppLocalizations.of(context)!.categories_newCategory,
      onSubmit: (name, color) => homeCubit.createCategory(name, color),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final scaler = MediaQuery.textScalerOf(context);

    return BlocBuilder<HomeCubit, HomeState>(builder: (context, state) {
      // Dates at the end: there is nothing to manage in it.
      final shown = state.categories.where(isShownCategory);
      final categories = [
        ...shown.where((category) => !isDateCategory(category)),
        ...shown.where(isDateCategory),
      ];
      final counts = tagEventCounts(state.events);

      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            sliver: SliverToBoxAdapter(
              child: FilterField(
                hintText: localization.categories_findTag,
                onChanged: (query) => setState(() => _query = query.trim()),
              ),
            ),
          ),
          if (_query.isNotEmpty)
            _FoundTags(
                categories: categories,
                managed: state.categories,
                query: _query,
                onOpen: _open)
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: _tileMaxWidth,
                  mainAxisSpacing: _gap,
                  crossAxisSpacing: _gap,
                  // 68 px, and as much more as the user's text size asks.
                  mainAxisExtent: 32 + scaler.scale(20) + scaler.scale(16),
                ),
                delegate: SliverChildListDelegate([
                  for (final category in categories)
                    _CategoryTile(
                      category: category,
                      tagNames: [
                        for (final tag in sortedTags([
                          for (final tag in category.tags)
                            if (tag.idParentTag == null) tag
                        ], TagSort.usage, counts: counts, locale: locale))
                          localizedTagName(tag.tag, locale)
                      ],
                      onTap: () => _open(category),
                    ),
                  _NewCategoryTile(onTap: _create),
                ]),
              ),
            ),
        ],
      );
    });
  }
}

/// A category: its name and how many tags it holds, over its most used tags
/// on one line, cut where the room ends.
class _CategoryTile extends StatelessWidget {
  final Category category;

  /// Its main tags as shown, the most used first.
  final List<String> tagNames;
  final VoidCallback onTap;

  const _CategoryTile(
      {required this.category, required this.tagNames, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final quiet = context.homl.ink.withValues(alpha: 0.72);

    return Material(
      color: categoryGround(context, category.color),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: categoryEdge(context, category.color)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      localizedCategoryName(category, localization),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16,
                          height: 1.25,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (tagNames.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${tagNames.length}',
                      semanticsLabel:
                          localization.categories_tagCount(tagNames.length),
                      style: TextStyle(
                          fontSize: 14,
                          height: 1.25,
                          fontWeight: FontWeight.w500,
                          color: quiet),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                tagNames.isEmpty
                    ? localization.categories_tagCount(0)
                    // More than the line ever shows.
                    : tagNames.take(8).join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, height: 1.25, color: quiet),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The last tile, in dashes: creates a category.
class _NewCategoryTile extends StatelessWidget {
  final VoidCallback onTap;

  const _NewCategoryTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final ink = context.homl.ink.withValues(alpha: 0.8);

    return Tooltip(
      message: localization.categories_newCategory,
      child: CustomPaint(
        painter: _DashedBorder(context.homl.ink.withValues(alpha: 0.35)),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(_DashedBorder.radius),
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, size: 20, color: ink),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    localization.categories_newShort,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600, color: ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  static const double radius = 16;
  static const double _dash = 5;
  static const double _space = 4;

  final Color color;

  const _DashedBorder(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75), const Radius.circular(radius)));
    for (final PathMetric metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += _dash + _space) {
        canvas.drawPath(metric.extractPath(at, at + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => oldDelegate.color != color;
}

/// What the field finds: the tags whose name, or a synonym's, holds the
/// typed text, under their category. A category found by its own name is
/// listed too, even without such a tag. A tap on a tag opens its sheet, on a
/// category its page.
class _FoundTags extends StatelessWidget {
  final List<Category> categories;

  /// Every category, for [canManageTags].
  final List<Category> managed;
  final String query;
  final void Function(Category category) onOpen;

  const _FoundTags(
      {required this.categories,
      required this.managed,
      required this.query,
      required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final needle = foldForSearch(query);

    final found = <(Category, List<Tag>)>[];
    for (final category in categories) {
      final ids = tagsMatching(category, query, locale);
      final name = localizedCategoryName(category, localization);
      if (ids.isEmpty && !foldForSearch(name).contains(needle)) continue;
      found.add((
        category,
        [
          for (final tag in category.tags)
            if (ids.contains(tag.id)) tag
        ]
      ));
    }

    if (found.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Text(localization.categories_noTagFound,
              textAlign: TextAlign.center),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.only(bottom: 24),
      sliver: SliverList.builder(
        itemCount: found.length,
        itemBuilder: (context, index) {
          final (category, tags) = found[index];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => onOpen(category),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: colorFromHex(category.color),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          localizedCategoryName(category, localization),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Icon(Icons.chevron_right,
                          size: 20,
                          color: context.homl.ink.withValues(alpha: 0.45)),
                    ],
                  ),
                ),
              ),
              if (tags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final tag in tags)
                        ManagedTagChip(
                            category: category,
                            tag: tag,
                            canManage: canManageTags(category, managed)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
