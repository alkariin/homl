import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:homl/data/models/event.dart';
import 'package:homl/helpers/colors.dart' as palette;
import 'package:homl/helpers/event_period.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/list/view/end_event.dart';

/// The "Ongoing" panel at the top of the Search tab: the open periods going
/// on today (see `ongoingEvents`), one row each — what it is, since when —
/// with an **End** button that closes it today, a toast offering to take it
/// back. A tap on a row opens the event's detail sheet, which can also end
/// it on another day. The first [shownRows] rows show; the others unfold
/// under a "N more" button.
class OngoingPanel extends StatefulWidget {
  /// The events going on, in the order to show them.
  final List<Event> events;

  /// What a row is called: its tags, or the start of its description.
  final String Function(Event event) label;

  /// The color of its dot ("#RRGGBB"), null for the neutral grey.
  final String? Function(Event event) color;

  final void Function(Event event) onTap;
  final DateTime today;

  static const int shownRows = 3;
  static const double sidePadding = 20;

  const OngoingPanel({
    required this.events,
    required this.label,
    required this.color,
    required this.onTap,
    required this.today,
    super.key,
  });

  @override
  State<OngoingPanel> createState() => _OngoingPanelState();
}

class _OngoingPanelState extends State<OngoingPanel> {
  bool _unfolded = false;

  void _end(Event event) {
    final l10n = AppLocalizations.of(context)!;
    endEventWithUndo(
      homeCubit: context.read<HomeCubit>(),
      messenger: ScaffoldMessenger.of(context),
      l10n: l10n,
      locale: Localizations.localeOf(context).toString(),
      event: event,
      day: widget.today,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.homl;
    final events = widget.events;
    final hidden = events.length - OngoingPanel.shownRows;
    final shown = _unfolded || hidden <= 0
        ? events
        : events.take(OngoingPanel.shownRows).toList();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: OngoingPanel.sidePadding),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.hairline),
        boxShadow: [
          BoxShadow(
              color: colors.shadow, blurRadius: 10, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Semantics(
              header: true,
              child: Row(children: [
                const FaIcon(FontAwesomeIcons.hourglassHalf,
                    size: 13, color: palette.yellow),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.event_ongoing,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${events.length}',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.ink.withValues(alpha: 0.6)),
                ),
              ]),
            ),
          ),
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            color: colors.hairline,
          ),
          for (final event in shown)
            _OngoingRow(
              event: event,
              label: widget.label(event),
              color: widget.color(event),
              today: widget.today,
              onTap: () => widget.onTap(event),
              onEnd: () => _end(event),
            ),
          if (hidden > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 4),
                child: TextButton.icon(
                  onPressed: () => setState(() => _unfolded = !_unfolded),
                  icon: Icon(_unfolded ? Icons.expand_less : Icons.expand_more,
                      size: 20),
                  label: Text(_unfolded
                      ? l10n.list_ongoingLess
                      : l10n.list_ongoingMore(hidden)),
                ),
              ),
            )
          else
            const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _OngoingRow extends StatelessWidget {
  final Event event;
  final String label;
  final String? color;
  final DateTime today;
  final VoidCallback onTap;
  final VoidCallback onEnd;

  const _OngoingRow({
    required this.event,
    required this.label,
    required this.color,
    required this.today,
    required this.onTap,
    required this.onEnd,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final muted = context.homl.ink.withValues(alpha: 0.6);
    final elapsed = ongoingLength(event.date, today);
    final since = elapsed == null
        ? l10n.list_ongoingStartedToday
        : '${sinceLabel(l10n, elapsed)} · '
            '${DateFormat.yMMMd(locale).format(event.date)}';
    // As on the rail of the list: the pastel a quarter of the way to black,
    // so it keeps its hue and still shows on the card.
    final dot = color == null
        ? context.homl.rule
        : Color.lerp(palette.colorFromHex(color!), Colors.black, .25)!;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dot,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  since,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: onEnd,
            icon: const Icon(Icons.check, size: 18),
            label: Text(l10n.list_ongoingEnd),
          ),
        ]),
      ),
    );
  }
}
