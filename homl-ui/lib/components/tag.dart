import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'package:homl/helpers/theme.dart';
import 'package:homl/helpers/colors.dart' as palette;

/// Tag chip: rounded rectangle tinted with the category color, label in
/// neutral ink so every pastel preset reads the same.
/// [large] bumps the paddings and font for prominent spots (the selected
/// tags above the search/insert inputs).
class Tag extends StatelessWidget {
  final int id;
  final String text;
  final String? color;

  /// Called on tap (e.g. open a date picker, insert the tag in a filter).
  final Function()? onTap;

  /// Called on long press. When null the tag is not removable (date tag).
  final Function(int id)? onDeleteTag;
  final bool isDate;

  /// A tag group (a shortcut for its tags), marked with a stack icon.
  final bool isGroup;

  /// A whole category (a filter of the Search tab), marked with the tags icon
  /// of the Categories tab.
  final bool isCategory;

  /// A search term the events must not match, marked with a ban icon.
  final bool excluded;
  final bool large;

  /// Shown after the label in a small pill when above zero: how many
  /// synonyms the tag stands for, in the Categories tab.
  final int count;

  static const double _fontSize = 13.5;
  static const double _largeFontSize = 15;
  static const double _verticalPadding = 5;
  static const double _largeVerticalPadding = 7;

  /// Width of the hairline border, which a Container adds around its padding.
  static const double _borderWidth = 1;

  static TextStyle _labelStyle(Color color, {required bool large}) => TextStyle(
        fontSize: large ? _largeFontSize : _fontSize,
        fontWeight: FontWeight.w500,
        color: color,
      );

  /// Laid-out height of a chip, under the ambient font and text scale. The
  /// event card needs it to fit whole tag rows in the room it can spare.
  static double heightOf(BuildContext context, {bool large = false}) {
    final painter = TextPainter(
      text: TextSpan(
        // Ascender + descender: the tallest line the label can produce.
        text: 'Hg',
        style: DefaultTextStyle.of(context)
            .style
            .merge(_labelStyle(Colors.black, large: large)),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();

    return painter.height +
        2 * (large ? _largeVerticalPadding : _verticalPadding) +
        2 * _borderWidth;
  }

  const Tag(
      {required this.id,
      required this.text,
      this.color,
      this.onTap,
      this.onDeleteTag,
      this.isDate = false,
      this.isGroup = false,
      this.isCategory = false,
      this.excluded = false,
      this.large = false,
      this.count = 0,
      super.key});

  @override
  Widget build(BuildContext context) {
    final Color base =
        color != null ? palette.colorFromHex(color!) : palette.yellow;
    final Color label = context.homl.ink.withValues(alpha: 0.75);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        onLongPress: onDeleteTag == null ? null : () => onDeleteTag!(id),
        child: Container(
          padding: large
              ? const EdgeInsets.symmetric(
                  horizontal: 14, vertical: _largeVerticalPadding)
              : const EdgeInsets.symmetric(
                  horizontal: 12, vertical: _verticalPadding),
          decoration: BoxDecoration(
            color: base.withValues(alpha: 0.35),
            // Hairline in a darkened shade of the category color: very light
            // pastels would otherwise melt into light backgrounds.
            border: Border.all(
                color: palette.darken(base, .3).withValues(alpha: 0.4),
                width: _borderWidth),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (excluded || isDate || isGroup || isCategory) ...[
                FaIcon(
                    excluded
                        ? FontAwesomeIcons.ban
                        : isDate
                            ? FontAwesomeIcons.calendar
                            : isCategory
                                ? FontAwesomeIcons.tags
                                : FontAwesomeIcons.layerGroup,
                    size: large ? 13 : 12,
                    color: label),
                const SizedBox(width: 5),
              ],
              // A label longer than the room the chip is given (a narrow grid
              // card) is truncated instead of overflowing its container.
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: _labelStyle(label, large: large),
                ),
              ),
              // Smaller than the label, so the chip keeps its height.
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: palette.darken(base, .3).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: label),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
