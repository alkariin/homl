import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/data/repositories/api.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:pinput/pinput.dart';

class PinDialog extends StatelessWidget {
  final Future<PinAuthResult> Function(String) onChanged;
  final VoidCallback? returnToLogin;

  /// Without a server: "Forgot your PIN?", the way out when there is no
  /// password to sign in with (data/local/local_lock.dart).
  final VoidCallback? forgotPin;

  /// In place of "Enter the PIN code".
  final String? title;

  const PinDialog(
      {super.key,
      required this.onChanged,
      this.returnToLogin,
      this.forgotPin,
      this.title});

  static Route<String> route(
      BuildContext context, Future<PinAuthResult> Function(String) onChanged,
      {VoidCallback? returnToLogin, VoidCallback? forgotPin, String? title}) {
    return DialogRoute<String>(
        context: context,
        builder: (_) => PinDialog(
            onChanged: onChanged,
            returnToLogin: returnToLogin,
            forgotPin: forgotPin,
            title: title));
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
        widthFactor: 1,
        child: PinDialogView(onChanged, returnToLogin,
            forgotPin: forgotPin, title: title));
  }
}

// -----

class PinDialogView extends StatefulWidget {
  final Future<PinAuthResult> Function(String) onChanged;
  final VoidCallback? returnToLogin;
  final VoidCallback? forgotPin;
  final String? title;

  const PinDialogView(this.onChanged, this.returnToLogin,
      {super.key, this.forgotPin, this.title});

  @override
  State<PinDialogView> createState() => _PinDialogViewState();
}

// -----

class _PinDialogViewState extends State<PinDialogView> {
  late final TextEditingController pinController;
  late final FocusNode focusNode;
  late final GlobalKey<FormState> formKey;

  bool showError = false;
  int? attemptsRemaining;

  /// The server could not be reached and the PIN cannot be checked offline
  /// on this device yet.
  bool unreachable = false;

  /// A check is running: it may wait for the server to time out before the
  /// offline check takes over.
  bool checking = false;

  /// Too many wrong PINs without a server: the seconds before a PIN is
  /// checked again, counted down here (the device checks the time anyway).
  int? _secondsLeft;
  Timer? _countdown;

  Duration? get _waitLeft =>
      _secondsLeft == null ? null : Duration(seconds: _secondsLeft!);

  void _startWait(Duration wait) {
    _secondsLeft = (wait.inMilliseconds / 1000).ceil();
    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      final left = _secondsLeft! - 1;
      if (left > 0) return setState(() => _secondsLeft = left);
      timer.cancel();
      setState(() {
        _secondsLeft = null;
        showError = false;
      });
      focusNode.requestFocus();
    });
  }

  /// "0:30", "12:05": what is left of the wait.
  static String _clock(Duration left) {
    final seconds = left.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    formKey = GlobalKey<FormState>();
    pinController = TextEditingController();
    focusNode = FocusNode();
  }

  @override
  void dispose() {
    _countdown?.cancel();
    pinController.dispose();
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var localization = AppLocalizations.of(context)!;
    const focusedBorderColor = Color.fromRGBO(23, 171, 144, 1);
    const fillColor = Color.fromRGBO(243, 246, 249, 0);
    const borderColor = Color.fromRGBO(23, 171, 144, 0.4);

    final defaultPinTheme = PinTheme(
      width: 56,
      height: 56,
      textStyle: TextStyle(fontSize: 22, color: context.homl.ink),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: borderColor),
      ),
    );

    final waitLeft = _waitLeft;
    return SimpleDialog(
        title: Text(widget.title ?? localization.account_enterPin),
        children: [
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Pinput(
                    controller: pinController,
                    focusNode: focusNode,
                    autofocus: true,
                    defaultPinTheme: defaultPinTheme,
                    separatorBuilder: (index) => const SizedBox(width: 8),
                    hapticFeedbackType: HapticFeedbackType.lightImpact,
                    readOnly: checking || waitLeft != null,
                    onCompleted: (value) async {
                      setState(() => checking = true);
                      final result =
                          await widget.onChanged(pinController.text);
                      if (!mounted) return;
                      setState(() => checking = false);
                      // On lockout the auth status stream drives the
                      // navigation away from this dialog: do nothing here.
                      if (!result.success && !result.locked) {
                        pinController.text = "";
                        setState(() {
                          showError = true;
                          attemptsRemaining = result.attemptsRemaining;
                          unreachable = result.unreachable;
                        });
                        final wait = result.retryAfter;
                        if (wait != null) setState(() => _startWait(wait));
                      }
                    },
                    forceErrorState: showError,
                    errorText: waitLeft != null
                        ? localization.account_pinWait(_clock(waitLeft))
                        : unreachable
                        ? localization.account_pinOfflineUnavailable
                        : attemptsRemaining != null
                            ? localization.account_pinAttemptsRemaining(
                                attemptsRemaining!)
                            : localization.account_pinIncorrect,
                    cursor: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 9),
                          width: 22,
                          height: 1,
                          color: focusedBorderColor,
                        ),
                      ],
                    ),
                    focusedPinTheme: defaultPinTheme.copyWith(
                      decoration: defaultPinTheme.decoration!.copyWith(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: focusedBorderColor),
                      ),
                    ),
                    submittedPinTheme: defaultPinTheme.copyWith(
                      decoration: defaultPinTheme.decoration!.copyWith(
                        color: fillColor,
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: focusedBorderColor),
                      ),
                    ),
                    errorPinTheme: defaultPinTheme.copyBorderWith(
                      border: Border.all(color: Colors.redAccent),
                    ),
                  ),
                ),
                if (checking)
                  const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: LinearProgressIndicator()),
                if (widget.forgotPin != null)
                  Container(
                      margin: const EdgeInsets.only(top: 24, bottom: 4),
                      child: TextButton(
                        key: const Key('pin_forgot'),
                        onPressed: widget.forgotPin,
                        child: Text(localization.account_pinForgot),
                      )),
                if (widget.returnToLogin != null)
                  Container(
                      margin: const EdgeInsets.only(top: 30, bottom: 10),
                      child: OutlinedButton(
                        onPressed: () {
                          widget.returnToLogin!();
                        },
                        child: Text(localization.account_returnToLogin),
                      ))
              ],
            ),
          ))
    ]);
  }
}
