import 'dart:developer';

import 'package:biometric_storage/biometric_storage.dart' show AuthException;
import 'package:material_ui/material_ui.dart';

import 'package:homl/components/pin_dialog.dart';
import 'package:homl/components/settings_group.dart';
import 'package:homl/data/local/local_lock.dart';
import 'package:homl/data/repositories/api.dart';
import 'package:homl/helpers/app_message.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/helpers/toast.dart';
import 'package:homl/l10n/app_localizations.dart';

/// The Security page's lock rows without a server: a PIN or the
/// fingerprint, checked on this device only (data/local/local_lock.dart).
/// One at a time, like with an account.
class LocalLockGroup extends StatefulWidget {
  const LocalLockGroup({super.key});

  @override
  State<LocalLockGroup> createState() => _LocalLockGroupState();
}

class _LocalLockGroupState extends State<LocalLockGroup> {
  LocalLockFactor? _factor;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final factor = await LocalLock.factor().catchError((Object error) {
      log('Local lock unreadable', name: 'LocalLockGroup', error: error);
      return LocalLockFactor.none;
    });
    if (mounted) setState(() => _factor = factor);
  }

  Future<void> _run(Future<void> Function() change) async {
    setState(() => _busy = true);
    try {
      await change();
    } finally {
      await _reload();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fingerprint(bool on) => _run(() async {
        final localization = AppLocalizations.of(context)!;
        if (!on) {
          await LocalLock.disable();
          return;
        }
        try {
          await LocalLock.enableFingerprint();
        } on AuthException catch (error) {
          log('Fingerprint unavailable', name: 'LocalLockGroup', error: error);
          if (mounted) {
            showToast(context,
                AppMessage.fingerprintUnavailable.localize(localization),
                isError: true);
          }
        } catch (error) {
          log('Fingerprint lock failed', name: 'LocalLockGroup', error: error);
          if (mounted) {
            showToast(
                context, AppMessage.unexpectedError.localize(localization),
                isError: true);
          }
        }
      });

  Future<void> _pin(bool on) => _run(() async {
        final localization = AppLocalizations.of(context)!;
        if (!on) {
          await LocalLock.disable();
          if (mounted) showToast(context, localization.account_pinDisabled);
          return;
        }
        // Twice: a typo here would lock the data for good.
        final first = await _askPin(localization.localLock_choosePin);
        if (first == null || !mounted) return;
        final second = await _askPin(localization.localLock_confirmPin);
        if (second == null || !mounted) return;
        if (first != second) {
          showToast(context, localization.localLock_pinMismatch, isError: true);
          return;
        }
        await LocalLock.setPin(first);
        if (mounted) showToast(context, localization.account_pinEnabled);
      });

  Future<String?> _askPin(String title) async {
    String? entered;
    await Navigator.push(
        context,
        PinDialog.route(context, (pin) {
          entered = pin;
          Navigator.pop(context);
          return Future.value(const PinAuthResult(success: true));
        }, title: title));
    return entered;
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final factor = _factor;
    final enabled = factor != null && !_busy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsGroup(children: [
          SwitchListTile(
            key: const Key('localLock_fingerprint'),
            title: Text(localization.account_fingerprintSwitchText),
            value: factor == LocalLockFactor.fingerprint,
            onChanged: enabled ? _fingerprint : null,
            secondary: const Icon(Icons.fingerprint),
          ),
          SwitchListTile(
            key: const Key('localLock_pin'),
            title: Text(localization.account_pinSwitchText),
            value: factor == LocalLockFactor.pin,
            onChanged: enabled ? _pin : null,
            secondary: const Icon(Icons.pin_outlined),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            localization.localLock_info,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: context.homl.ink.withValues(alpha: 0.6)),
          ),
        ),
      ],
    );
  }
}
