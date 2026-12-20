import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:homl/data/models/event.dart';
import 'package:homl/data/sync/offline_writes.dart';
import 'package:homl/helpers/date_entry.dart';
import 'package:homl/helpers/event_period.dart';
import 'package:homl/helpers/toast.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';

/// Ends the open period of [event] on [day] and confirms it with a toast
/// that can take it back ("Ended today · Undo"): the shortcut of the
/// "Ongoing" panel and of the detail sheet, in place of the edit form.
///
/// Everything it needs is resolved by the caller beforehand, as the sheet
/// closes before the request goes: [messenger] outlives it, and so does the
/// [homeCubit] the undo goes through. The toast comes once the change went
/// out (or waits on this device, which it then says); a failure is said by
/// the cubit's error modal instead.
Future<void> endEventWithUndo({
  required HomeCubit homeCubit,
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required String locale,
  required Event event,
  required DateTime day,
}) async {
  final outcome = await homeCubit.endEvent(event, day);
  if (outcome == null) return;

  final String message;
  if (outcome == WriteOutcome.queued) {
    message = l10n.sync_savedOffline;
  } else if (dayOf(day) == dayOf(DateTime.now())) {
    message = l10n.event_endedToday;
  } else {
    message = l10n.event_endedOn(DateFormat.yMMMMd(locale).format(day));
  }
  showToastWith(
    messenger,
    message,
    action: SnackBarAction(
      label: l10n.global_undo,
      // The event as it was: open, from the same start.
      onPressed: () => homeCubit.setPeriod(event, isOngoing: true),
    ),
  );
}

/// Whether "end today" makes sense for [event]: an open period that has
/// started. One that starts later can only end on a day picked from its
/// start on.
bool canEndToday(Event event, DateTime today) =>
    event.isOngoing && !dayOf(event.date).isAfter(dayOf(today));

/// The day an open period ended, picked from its start on (earlier days are
/// not offered); null when the picker is dismissed. It opens on today, or on
/// the start when that is still to come.
Future<DateTime?> pickEndDay(BuildContext context, Event event) {
  final today = DateTime.now();
  final start = event.date;
  return showDatePicker(
    context: context,
    initialDate: dayOf(start).isAfter(dayOf(today)) ? start : today,
    firstDate: start,
    lastDate: DateTime(2100),
    calendarDelegate: const DigitsDateCalendarDelegate(),
  );
}
