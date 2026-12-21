import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:homl/helpers/local_storage_manager.dart';

/// Whether the app runs without a server (homl-web/docs/local-mode.md): the
/// data then lives on this device only, answered by the LocalServer
/// (data/local/local_server.dart) in place of the network. A setting of the
/// device, read before the first frame (main.dart) so the Api starts on the
/// right side.
class LocalMode {
  LocalMode._();

  static bool _enabled = false;

  static bool get enabled => _enabled;

  /// Reads the saved choice; a storage failure reads as "with a server",
  /// whose login screen offers the way back.
  static Future<void> load() async {
    try {
      _enabled = await LocalStorageManager.getBool(LocalStorageKey.localMode);
    } catch (error) {
      log('Could not read the local mode', name: 'LocalMode', error: error);
      _enabled = false;
    }
  }

  /// Saves the choice, then applies it.
  static Future<void> set(bool enabled) async {
    if (enabled) {
      await LocalStorageManager.setBool(LocalStorageKey.localMode, true);
    } else {
      await LocalStorageManager.remove(LocalStorageKey.localMode);
    }
    _enabled = enabled;
  }

  /// For the tests, which have no storage to load it from.
  @visibleForTesting
  static void setForTesting(bool enabled) => _enabled = enabled;
}
