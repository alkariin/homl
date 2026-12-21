import 'dart:developer';

import 'package:homl/data/local/local_lock.dart';
import 'package:homl/data/local/local_server.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/repositories/api.dart';
import 'package:homl/data/repositories/categories.repository.dart';
import 'package:homl/data/repositories/data_transfer.repository.dart';
import 'package:homl/data/repositories/events.repository.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/data/repositories/tags.repository.dart';
import 'package:homl/data/sync/outbox.dart';
import 'package:homl/data/transfer/export_file.dart';
import 'package:homl/helpers/e2ee.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/local_storage_manager.dart';
import 'package:homl/helpers/server_reachability.dart';
import 'package:homl/helpers/signed_in_account.dart';

/// What moving the device data into an account did.
class MoveToAccountResult {
  final ImportReport report;

  /// Some of it was refused by the server: the device keeps its copy, which
  /// "Use without a server" on the sign-in screen opens again.
  bool get keptOnDevice => report.skipped > 0;

  const MoveToAccountResult(this.report);
}

/// Moves the data between an account and the no-server mode
/// (homl-web/docs/local-mode.md, "Switching"). Both ways go through the
/// import ([DataTransferRepository.import]): what the target already holds
/// is skipped, so nothing is ever doubled, and a move cut short is finished
/// by running it again.
class LocalTransfer {
  LocalTransfer({
    required this.api,
    required this.categoriesRepository,
    required this.tagsRepository,
    required this.eventsRepository,
    required this.settingsRepository,
  });

  final Api api;
  final CategoriesRepository categoriesRepository;
  final TagsRepository tagsRepository;
  final EventsRepository eventsRepository;
  final SettingsRepository settingsRepository;

  /// [LocalStorageKey.localTransfer] until an account signs in.
  static const _nextAccount = 'next';

  late final DataTransferRepository _transfer = DataTransferRepository(
    categoriesRepository: categoriesRepository,
    tagsRepository: tagsRepository,
    eventsRepository: eventsRepository,
  );

  /// From the signed-in account to this device: its data is copied here,
  /// then the session ends, and the app goes on without a server. The
  /// account on the server stays as it is.
  ///
  /// Throws [ImportUnavailableFailure], before anything changes, when the
  /// server is out of reach or changes still wait to be sent: the copy has
  /// to be the account as the server holds it.
  Future<ImportReport> moveToDevice() async {
    if (await Outbox.instance.shouldQueue()) {
      throw ImportUnavailableFailure(
          pendingChanges: !ServerReachability.instance.isOffline);
    }
    final List<Category> categories;
    final List<Event> events;
    try {
      categories =
          await categoriesRepository.getCategories(cacheFallback: false);
      events = await eventsRepository.getEvents(cacheFallback: false);
    } catch (_) {
      if (ServerReachability.instance.isOffline) {
        throw const ImportUnavailableFailure(pendingChanges: false);
      }
      rethrow;
    }
    final settings = settingsRepository.current;
    final file =
        ExportFile.fromData(categories, events, exportedAt: DateTime.now());

    // The data is in memory: the server session can go. The device data
    // opens before anything is written, so data that cannot be opened stops
    // the move here, the account still signed in.
    await LocalServer.instance
        .open(language: (settings?.language ?? Language.en).name);
    try {
      await api.api.post<void>('/logout');
    } catch (err) {
      // Offline or refused: the session still ends here.
      log('Logout request failed', name: 'LocalTransfer', error: err);
    }
    await api.closeSession();
    await LocalStorageManager.remove(LocalStorageKey.localTransfer);
    await LocalMode.set(true);
    api.useLocalServer();

    try {
      if (settings != null) await settingsRepository.setSettings(settings);
      return await _transfer.import(file);
    } finally {
      // Home again, on the device data: whatever the import did, the server
      // account is untouched and the mode is on. Through unknown first: the
      // app is signed in already, and the AuthenticationCubit lets the same
      // status through only once, so a lone authenticated would navigate
      // nowhere.
      api.updateStatus(AuthenticationStatus.unknown);
      api.updateStatus(AuthenticationStatus.authenticated);
    }
  }

  /// Whether the device data waits to move into the signed-in account. The
  /// first account signed in after leaving the no-server mode is the one:
  /// it is recorded, and no other account ever receives the data.
  static Future<bool> pendingForSignedInAccount() async {
    if (LocalMode.enabled) return false;
    final target =
        await LocalStorageManager.getValue(LocalStorageKey.localTransfer);
    if (target == null) return false;
    final account = await signedInAccountId();
    if (account == null) return false;
    if (target == _nextAccount) {
      await LocalStorageManager.setValue(
          LocalStorageKey.localTransfer, account);
      return true;
    }
    return target == account;
  }

  /// Leaving the no-server mode: the device data stays, to move into the
  /// next account signed in ([pendingForSignedInAccount]).
  static Future<void> markForNextAccount() =>
      LocalStorageManager.setValue(LocalStorageKey.localTransfer, _nextAccount);

  /// Whether leaving the no-server mode left data for an account.
  static Future<bool> waitingForAccount() async =>
      await LocalStorageManager.getValue(LocalStorageKey.localTransfer) !=
          null &&
      await LocalServer.instance.hasData();

  /// The move is given up: back to the no-server mode, or nothing to move.
  static Future<void> cancel() =>
      LocalStorageManager.remove(LocalStorageKey.localTransfer);

  /// From this device to the signed-in account: the device data is added to
  /// it (the import rules), then erased from the device.
  ///
  /// Throws [ImportUnavailableFailure] when the server is out of reach and
  /// [ImportInterruptedFailure] when the connection drops: the device keeps
  /// its data and the move is tried again on the next start.
  Future<MoveToAccountResult> moveToAccount(
      {void Function(int done, int total)? onProgress}) async {
    // Fresh, and through the E2EE gate: an encrypted account takes the data
    // only once its key is unlocked, or the import would write it in clear.
    final settings = await settingsRepository.getSettings();
    if (settings == null || (settings.isE2eeEnabled && !E2ee().enabled)) {
      throw const ImportUnavailableFailure(pendingChanges: false);
    }

    final ExportFile? file;
    try {
      file = await LocalServer.instance.snapshot();
    } on LocalDataUnreadable {
      // Nothing can read it again: nothing to move.
      await cancel();
      rethrow;
    }
    if (file == null) {
      await cancel();
      return MoveToAccountResult(ImportReport());
    }

    final result = MoveToAccountResult(
        await _transfer.import(file, onProgress: onProgress));
    if (!result.keptOnDevice) {
      await LocalServer.instance.erase();
      await LocalLock.disable();
    }
    await cancel();
    return result;
  }
}
