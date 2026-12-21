import 'dart:convert';
import 'dart:developer';
import 'dart:math' show Random, min;

import 'package:flutter/foundation.dart';

import 'package:homl/helpers/biometric_storage.dart' as biometric;
import 'package:homl/helpers/local_storage_manager.dart';
import 'package:homl/helpers/pin_verifier.dart';

/// What locks the no-server data when the app opens.
enum LocalLockFactor { none, pin, fingerprint }

/// The answer to a PIN.
sealed class LocalPinCheck {
  const LocalPinCheck();
}

class LocalPinMatch extends LocalPinCheck {
  const LocalPinMatch();
}

/// Wrong, with [triesLeft] before the first wait.
class LocalPinMismatch extends LocalPinCheck {
  final int triesLeft;

  const LocalPinMismatch(this.triesLeft);
}

/// No PIN is checked for [wait]: too many wrong ones in a row.
class LocalPinWait extends LocalPinCheck {
  final Duration wait;

  const LocalPinWait(this.wait);
}

/// The lock of the no-server mode (homl-web/docs/local-mode.md, "Lock"): a
/// PIN or the fingerprint, checked on this device only. There is no server
/// to lock out to and no password to come back with, so wrong PINs cost
/// time instead: [freeTries] in a row, then a wait that doubles with each
/// further one, up to [maxWait]. Forgetting the PIN leaves one way back in:
/// erasing the device data.
///
/// The lock goes with the device data, not with a session: it stays while
/// the data waits for an account, and goes when the data is erased.
class LocalLock {
  LocalLock._();

  static const freeTries = 3;
  static const firstWait = Duration(seconds: 30);
  static const maxWait = Duration(hours: 1);

  /// The device clock: the wait counts on it.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// The fingerprint-protected entry (helpers/biometric_storage.dart),
  /// replaced by the tests.
  @visibleForTesting
  static Future<void> Function(String secret) writeEntry =
      biometric.writeLocalLockEntry;
  @visibleForTesting
  static Future<String?> Function() readEntry = biometric.readLocalLockEntry;
  @visibleForTesting
  static Future<void> Function() removeEntry = biometric.removeLocalLockEntry;

  static Future<LocalLockFactor> factor() async {
    if (await LocalStorageManager.getValue(LocalStorageKey.localPin) != null) {
      return LocalLockFactor.pin;
    }
    if (await LocalStorageManager.getBool(LocalStorageKey.localFingerprint)) {
      return LocalLockFactor.fingerprint;
    }
    return LocalLockFactor.none;
  }

  /// Locks with [pin], in place of the fingerprint if it was on.
  static Future<void> setPin(String pin) async {
    final record = await PinVerifier.hash(pin);
    await _forgetFingerprint();
    await LocalStorageManager.setValue(LocalStorageKey.localPin, record);
    await _resetTries();
  }

  /// Locks with the fingerprint, in place of the PIN. The OS asks for it
  /// once now; throws when it cannot ([biometric.AuthException]).
  static Future<void> enableFingerprint() async {
    final random = Random.secure();
    final secret = base64.encode(
        List<int>.generate(32, (_) => random.nextInt(256), growable: false));
    await writeEntry(secret);
    await LocalStorageManager.setBool(LocalStorageKey.localFingerprint, true);
    await LocalStorageManager.remove(LocalStorageKey.localPin);
    await _resetTries();
  }

  /// No lock any more. Never throws: it runs inside flows that must end,
  /// like erasing the data.
  static Future<void> disable() async {
    try {
      await LocalStorageManager.remove(LocalStorageKey.localPin);
      await _resetTries();
      await _forgetFingerprint();
    } catch (error) {
      log('Local lock could not be cleared', name: 'LocalLock', error: error);
    }
  }

  /// Checks [pin]. While a wait runs, no PIN is checked, and none counts.
  static Future<LocalPinCheck> verifyPin(String pin) async {
    final record = await LocalStorageManager.getValue(LocalStorageKey.localPin);
    // No PIN to check against (a fingerprint lock, or none): nothing opens
    // with a PIN.
    if (record == null) return const LocalPinMismatch(0);

    final left = await waitLeft();
    if (left != null) return LocalPinWait(left);

    final bool match;
    try {
      match = await PinVerifier.matches(record, pin);
    } on FormatException {
      // A record that cannot be read checks nothing: the data stays locked,
      // and "Forgot your PIN?" is the way out.
      return const LocalPinMismatch(0);
    }
    if (match) {
      await _resetTries();
      return const LocalPinMatch();
    }

    final failures = await _failures() + 1;
    await LocalStorageManager.setValue(
        LocalStorageKey.localPinFailures, '$failures');
    if (failures < freeTries) return LocalPinMismatch(freeTries - failures);

    final wait = waitAfter(failures);
    await LocalStorageManager.setValue(LocalStorageKey.localPinRetryAt,
        now().add(wait).toUtc().toIso8601String());
    return LocalPinWait(wait);
  }

  /// The wait after the [failures]th wrong PIN in a row: none for the
  /// first [freeTries] - 1, then [firstWait], doubled with each one more.
  @visibleForTesting
  static Duration waitAfter(int failures) {
    if (failures < freeTries) return Duration.zero;
    final doublings = min(failures - freeTries, 20);
    final wait = firstWait * (1 << doublings);
    return wait > maxWait ? maxWait : wait;
  }

  /// What is left of the running wait, null when none runs.
  static Future<Duration?> waitLeft() async {
    final raw =
        await LocalStorageManager.getValue(LocalStorageKey.localPinRetryAt);
    final retryAt = raw == null ? null : DateTime.tryParse(raw);
    if (retryAt == null) return null;
    final left = retryAt.difference(now());
    if (left <= Duration.zero) return null;
    // A clock set back would stretch the wait: never past the longest.
    return left > maxWait ? maxWait : left;
  }

  /// Opens with the fingerprint: the OS prompt has to release the entry.
  static Future<bool> unlockWithFingerprint() async {
    try {
      final secret = await readEntry();
      return secret != null && secret.isNotEmpty;
    } catch (error) {
      log('Fingerprint prompt failed', name: 'LocalLock', error: error);
      return false;
    }
  }

  static Future<int> _failures() async =>
      int.tryParse(await LocalStorageManager.getValue(
              LocalStorageKey.localPinFailures) ??
          '') ??
      0;

  static Future<void> _resetTries() async {
    await LocalStorageManager.remove(LocalStorageKey.localPinFailures);
    await LocalStorageManager.remove(LocalStorageKey.localPinRetryAt);
  }

  static Future<void> _forgetFingerprint() async {
    final wasOn =
        await LocalStorageManager.getBool(LocalStorageKey.localFingerprint);
    await LocalStorageManager.remove(LocalStorageKey.localFingerprint);
    if (!wasOn) return;
    try {
      await removeEntry();
    } catch (error) {
      // A leftover entry opens nothing once the flag is gone.
      log('Fingerprint entry could not be removed',
          name: 'LocalLock', error: error);
    }
  }
}
