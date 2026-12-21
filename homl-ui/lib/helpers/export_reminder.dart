import 'dart:developer';

import 'package:homl/helpers/local_storage_manager.dart';

/// When to suggest an export: once the account holds [threshold] events, a
/// dialog offers a password-protected copy to keep (homl-ui/README.md, "Data
/// export & import").
///
/// What is stored is the number of events at the last reminder or export
/// ([LocalStorageKey.exportReminderCount]), on this device:
///
/// - with a server, the reminder comes once: none before, [threshold] events
///   now. An export made earlier counts as one, the user already knows;
/// - with [repeat] (the data lives on this device only), it comes back every
///   [threshold] events since the last reminder or export.
class ExportReminder {
  ExportReminder._();

  static const threshold = 50;

  /// Whether the reminder is due now that the account holds [eventCount]
  /// events. A storage failure reads as "not due": the reminder is a nicety.
  static Future<bool> isDue(int eventCount, {bool repeat = false}) async {
    if (eventCount < threshold) return false;
    try {
      final last = await _lastCount();
      if (last == null) return true;
      return repeat && eventCount >= last + threshold;
    } catch (error) {
      log('Could not read the reminder', name: 'ExportReminder', error: error);
      return false;
    }
  }

  /// The reminder was shown, or an export made, while the account held
  /// [eventCount] events.
  static Future<void> markDone(int eventCount) async {
    try {
      await LocalStorageManager.setValue(
          LocalStorageKey.exportReminderCount, '$eventCount');
    } catch (error) {
      log('Could not save the reminder', name: 'ExportReminder', error: error);
    }
  }

  static Future<int?> _lastCount() async {
    final stored =
        await LocalStorageManager.getValue(LocalStorageKey.exportReminderCount);
    return stored == null ? null : int.tryParse(stored);
  }
}
