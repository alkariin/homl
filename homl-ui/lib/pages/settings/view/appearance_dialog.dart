import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/l10n/app_localizations.dart';

import 'package:homl/pages/app/bloc/app_cubit.dart';

/// What the settings call an appearance.
String themeModeLabel(AppLocalizations l10n, ThemeMode mode) => switch (mode) {
      ThemeMode.system => l10n.settings_themeSystem,
      ThemeMode.light => l10n.settings_themeLight,
      ThemeMode.dark => l10n.settings_themeDark,
    };

/// What the settings call a [ColorTheme].
String colorThemeLabel(AppLocalizations l10n, ColorTheme theme) =>
    switch (theme) {
      ColorTheme.plain => l10n.settings_colorThemePlain,
      ColorTheme.ivory => l10n.settings_colorThemeIvory,
    };

/// The appearance in a few words, under its entry in the drawer: the mode
/// alone with the plain colors (the default), "mode · colors" otherwise.
String appearanceLabel(
        AppLocalizations l10n, ThemeMode mode, ColorTheme theme) =>
    theme == ColorTheme.plain
        ? themeModeLabel(l10n, mode)
        : '${themeModeLabel(l10n, mode)} · ${colorThemeLabel(l10n, theme)}';

/// Lets the user pick the appearance: the mode (as the system, light or
/// dark) and the colors (plain or ivory). A pick is applied at once, closes
/// the dialog and is kept on this device (see [AppCubit.updateThemeMode],
/// [AppCubit.updateColorTheme]).
class AppearanceDialog {
  static Route<void> route(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final appCubit = context.read<AppCubit>();
    final currentMode = appCubit.state.themeMode;
    final currentTheme = appCubit.state.colorTheme;

    Widget option(BuildContext dialogContext,
            {required bool selected,
            required String label,
            required Future<void> Function() pick}) =>
        ListTile(
          leading: Icon(selected
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked),
          title: Text(label),
          onTap: () {
            unawaited(pick());
            Navigator.of(dialogContext).pop();
          },
        );

    return DialogRoute<void>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(localizations.settings_selectAppearance),
        children: [
          _Heading(localizations.settings_themeMode),
          for (final mode in ThemeMode.values)
            option(dialogContext,
                selected: mode == currentMode,
                label: themeModeLabel(localizations, mode),
                pick: () => appCubit.updateThemeMode(mode)),
          _Heading(localizations.settings_colorTheme),
          for (final theme in ColorTheme.values)
            option(dialogContext,
                selected: theme == currentTheme,
                label: colorThemeLabel(localizations, theme),
                pick: () => appCubit.updateColorTheme(theme)),
        ],
      ),
    );
  }
}

/// The small title over each group of choices.
class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.homl.ink.withValues(alpha: 0.6)),
        ),
      ),
    );
  }
}
