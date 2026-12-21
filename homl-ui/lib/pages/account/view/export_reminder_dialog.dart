
import 'package:material_ui/material_ui.dart';

import 'package:homl/data/repositories/data_transfer.repository.dart';
import 'package:homl/helpers/app_message.dart';
import 'package:homl/helpers/e2ee.dart';
import 'package:homl/helpers/export_reminder.dart';
import 'package:homl/helpers/toast.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/account/bloc/data_transfer_cubit.dart';
import 'package:homl/pages/account/view/data_transfer_group.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';

/// The export reminder: the account holds [eventCount] events, a copy of
/// one's own is worth keeping. Friendly on purpose — a habit worth having,
/// never a warning about the server. Pops true for "Export now".
class ExportReminderDialog extends StatelessWidget {
  final int eventCount;

  const ExportReminderDialog({required this.eventCount, super.key});

  static Future<bool?> show(BuildContext context, {required int eventCount}) =>
      showDialog<bool>(
          context: context,
          builder: (_) => ExportReminderDialog(eventCount: eventCount));

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    return AlertDialog(
      icon: const Icon(Icons.inventory_2_outlined),
      title: Text(localization.exportReminder_title(eventCount)),
      content: Text(localization.exportReminder_body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(localization.exportReminder_later),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(localization.exportReminder_export),
        ),
      ],
    );
  }
}

/// Shows the reminder when it is due for the events [homeCubit] holds
/// ([ExportReminder]), and runs the export, password on, when the user
/// accepts. "Later" counts too: the reminder is not shown again for those
/// events. [repeat]: see [ExportReminder.isDue].
Future<void> remindToExport(BuildContext context, HomeCubit homeCubit,
    {bool repeat = false}) async {
  final count = homeCubit.state.events.length;
  if (!await ExportReminder.isDue(count, repeat: repeat)) return;
  if (!context.mounted) return;
  await ExportReminder.markDone(count);
  if (!context.mounted) return;

  final accepted = await ExportReminderDialog.show(context, eventCount: count);
  if (accepted != true || !context.mounted) return;

  final localization = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  // Built on the home page's repositories, like the account page's: the
  // export reads through them.
  final cubit = DataTransferCubit(DataTransferRepository(
    categoriesRepository: homeCubit.categoriesRepository,
    tagsRepository: homeCubit.tagsRepository,
    eventsRepository: homeCubit.eventsRepository,
  ));
  // No transfer group listens to this cubit: its failures are said here.
  final failures = cubit.stream.listen((state) {
    final modal = state.modal;
    if (modal != null) {
      showToastWith(messenger, modal.localize(localization), isError: true);
    }
  });
  try {
    await exportData(context, cubit,
        isE2eeEnabled: E2ee().enabled, protect: true, eventCount: count);
  } finally {
    await failures.cancel();
    await cubit.close();
  }
}
