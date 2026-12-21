import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:homl/data/local/local_server.dart';
import 'package:homl/data/local/local_transfer.dart';
import 'package:homl/data/repositories/categories.repository.dart';
import 'package:homl/data/repositories/data_transfer.repository.dart';
import 'package:homl/data/repositories/events.repository.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/data/repositories/tags.repository.dart';
import 'package:homl/data/repositories/users.repository.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/toast.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/login/view/local_mode_dialog.dart';

/// The switches of the drawer's "Without a server" row, and the move that
/// follows leaving it (homl-web/docs/local-mode.md, "Switching").
LocalTransfer _transferOf(BuildContext context) => LocalTransfer(
      api: context.read<UsersRepository>().apiInstance,
      categoriesRepository: context.read<CategoriesRepository>(),
      tagsRepository: context.read<TagsRepository>(),
      eventsRepository: context.read<EventsRepository>(),
      settingsRepository: context.read<SettingsRepository>(),
    );

/// The signed-in account goes on without a server: the warning first, then
/// its data copied to this device, the session closed. The app reopens on
/// the device data once done.
Future<void> moveAccountToDevice(BuildContext context) async {
  final localization = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final transfer = _transferOf(context);
  if (!await LocalModeDialog.show(context, fromAccount: true)) return;
  if (!context.mounted) return;

  final navigator = Navigator.of(context);
  _showProgress(context, localization.localSwitch_toDevice);
  try {
    await transfer.moveToDevice();
  } on ImportUnavailableFailure catch (failure) {
    navigator.pop();
    showToastWith(
        messenger,
        failure.pendingChanges
            ? localization.localSwitch_pendingChanges
            : localization.localSwitch_offline,
        isError: true);
  } on LocalDataUnreadable {
    navigator.pop();
    showToastWith(messenger, localization.localMode_cannotOpen, isError: true);
  } catch (error) {
    log('Move to the device failed', name: 'LocalSwitch', error: error);
    // Before the switch, still signed in: the dialog goes. After it, the app
    // already reopens on the device data, the account on the server
    // untouched either way.
    if (!LocalMode.enabled) navigator.pop();
    showToastWith(messenger, localization.localSwitch_toDeviceFailed,
        isError: true);
  }
}

/// Back to a server: the sign-in screen, the device data waiting there to
/// move into the account signed in next.
Future<void> leaveDevice(BuildContext context) async {
  final users = context.read<UsersRepository>();
  if (!await LeaveLocalModeDialog.show(context)) return;
  await users.leaveLocalMode();
}

/// After a sign-in that follows leaving the no-server mode: the device data
/// moves into the account, then leaves the device. Cut short, it is tried
/// again on the next start.
Future<void> moveDeviceDataToAccount(BuildContext context) async {
  if (!await LocalTransfer.pendingForSignedInAccount()) return;
  if (!context.mounted) return;
  final localization = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final transfer = _transferOf(context);
  final progress = ValueNotifier<(int, int)>((0, 0));

  _showProgress(context, localization.localSwitch_toAccount,
      progress: progress);
  try {
    final result = await transfer.moveToAccount(
        onProgress: (done, total) => progress.value = (done, total));
    navigator.pop();
    showToastWith(
        messenger,
        result.keptOnDevice
            ? localization.localSwitch_toAccountPartly(result.report.skipped)
            : localization.localSwitch_toAccountDone,
        isError: result.keptOnDevice,
        duration: const Duration(seconds: 5));
  } on LocalDataUnreadable {
    navigator.pop();
    showToastWith(messenger, localization.localMode_cannotOpen, isError: true);
  } on ImportUnavailableFailure {
    navigator.pop();
    showToastWith(messenger, localization.localSwitch_toAccountLater,
        isError: true);
  } catch (error) {
    // ImportInterruptedFailure among others: what reached the account
    // stays, the rest moves on the next try.
    log('Move to the account failed', name: 'LocalSwitch', error: error);
    navigator.pop();
    showToastWith(messenger, localization.localSwitch_toAccountLater,
        isError: true);
  } finally {
    progress.dispose();
  }
}

void _showProgress(BuildContext context, String title,
    {ValueListenable<(int, int)>? progress}) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => LocalSwitchProgressDialog(title: title, progress: progress),
  );
}

/// The move under way: it cannot be dismissed, and says to keep the app
/// open.
class LocalSwitchProgressDialog extends StatelessWidget {
  const LocalSwitchProgressDialog(
      {super.key, required this.title, this.progress});

  final String title;
  final ValueListenable<(int, int)>? progress;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    Widget bar((int, int) value) => LinearProgressIndicator(
        value: value.$2 == 0 ? null : value.$1 / value.$2);

    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (progress == null)
              bar((0, 0))
            else
              ValueListenableBuilder<(int, int)>(
                valueListenable: progress!,
                builder: (_, value, __) => bar(value),
              ),
            const SizedBox(height: 16),
            Text(localization.import_keepOpen,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Before leaving the no-server mode: what happens to the device data.
class LeaveLocalModeDialog extends StatelessWidget {
  const LeaveLocalModeDialog({super.key});

  static Future<bool> show(BuildContext context) async =>
      await showDialog<bool>(
          context: context, builder: (_) => const LeaveLocalModeDialog()) ==
      true;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(localization.localSwitch_leaveTitle),
      content: Text(localization.localSwitch_leaveInfo),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(localization.global_cancel)),
        TextButton(
            key: const Key('localSwitch_leave'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(localization.localSwitch_leave)),
      ],
    );
  }
}
