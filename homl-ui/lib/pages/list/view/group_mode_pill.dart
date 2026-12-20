import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'package:homl/helpers/colors.dart' as palette;
import 'package:homl/helpers/theme.dart';
import 'package:homl/l10n/app_localizations.dart';

/// Next to a group filter of the Search tab: whether the events need one of
/// the group's tags ("any") or all of them ("all"). A tap switches; the
/// chip beside it still removes the filter, like any chip.
class GroupModePill extends StatelessWidget {
  final bool all;

  /// The group's category color, for the hairline it shares with the chip.
  final String? color;
  final VoidCallback onTap;

  const GroupModePill(
      {required this.all, required this.color, required this.onTap, super.key});

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final base = color == null ? palette.yellow : palette.colorFromHex(color!);
    final ink = context.homl.ink.withValues(alpha: 0.75);

    return Tooltip(
      message: all
          ? localization.list_groupAllTooltip
          : localization.list_groupAnyTooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border.all(
                  color: palette.darken(base, .3).withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  all ? localization.list_groupAll : localization.list_groupAny,
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600, color: ink),
                ),
                const SizedBox(width: 6),
                FaIcon(FontAwesomeIcons.arrowRightArrowLeft,
                    size: 11, color: ink.withValues(alpha: 0.6)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
