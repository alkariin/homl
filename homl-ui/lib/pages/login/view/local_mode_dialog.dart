import 'package:material_ui/material_ui.dart';

import 'package:homl/l10n/app_localizations.dart';

/// Before the app runs without a server (homl-web/docs/local-mode.md): the
/// data then lives on this phone only, and the user keeps it safe. The
/// start button waits for the box saying so to be ticked. Pops true to go
/// ahead.
class LocalModeDialog extends StatefulWidget {
  const LocalModeDialog({super.key, this.fromAccount = false});

  /// Asked from a signed-in account (the drawer): its data is copied here
  /// and it is signed out, the account on the server left as it is.
  final bool fromAccount;

  static Future<bool> show(BuildContext context,
          {bool fromAccount = false}) async =>
      await showDialog<bool>(
          context: context,
          builder: (_) => LocalModeDialog(fromAccount: fromAccount)) ==
      true;

  /// The device data cannot be opened any more (its key is gone, say after
  /// a restore from a backup): nothing can read it again. True to replace
  /// it with a fresh journal.
  static Future<bool> confirmStartOver(BuildContext context) async {
    final localization = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(localization.localMode_unreadableTitle),
        content: Text(localization.localMode_unreadableInfo),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(localization.global_cancel)),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(localization.localMode_startOver)),
        ],
      ),
    );
    return confirmed == true;
  }

  @override
  State<LocalModeDialog> createState() => _LocalModeDialogState();
}

class _LocalModeDialogState extends State<LocalModeDialog> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;

    Widget point(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: 12),
              Expanded(child: Text(text)),
            ],
          ),
        );

    return AlertDialog(
      title: Text(localization.localMode_title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
                widget.fromAccount
                    ? localization.localSwitch_intro
                    : localization.localMode_intro,
                style: textTheme.bodyMedium),
            if (widget.fromAccount)
              point(Icons.cloud_off_outlined, localization.localSwitch_account),
            point(Icons.smartphone_outlined, localization.localMode_onlyHere),
            point(Icons.back_hand_outlined, localization.localMode_responsible),
            point(Icons.download_outlined, localization.localMode_export),
            const SizedBox(height: 8),
            CheckboxListTile(
              key: const Key('localMode_understood'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _understood,
              title: Text(localization.localMode_understood),
              onChanged: (value) =>
                  setState(() => _understood = value ?? false),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(localization.global_cancel),
        ),
        TextButton(
          onPressed: _understood ? () => Navigator.pop(context, true) : null,
          child: Text(localization.localMode_start),
        ),
      ],
    );
  }
}
