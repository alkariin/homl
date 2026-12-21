import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'package:homl/components/logo.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/helpers/app_message.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/server_address.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/helpers/toast.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/account/view/account.dart';
import 'package:homl/pages/app/bloc/app_cubit.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/home/view/local_switch.dart';
import 'package:homl/pages/legal/legal.dart';
import 'package:homl/pages/settings/bloc/settings_cubit.dart';
import 'package:homl/pages/settings/view/appearance_dialog.dart';
import 'package:homl/pages/settings/view/home_tab_dialog.dart';
import 'package:homl/pages/settings/view/language_dialog.dart';

/// "App 0.1.0+1 · Server v0.1.0", each half only once known; the server half
/// turns into "unreachable" when /healthz did not answer, and is left out
/// without a server ([withServer] false).
String versionSummary(AppLocalizations l10n, SettingsState state,
    {bool withServer = true}) {
  final parts = <String>[];
  if (state.appVersion != null) {
    parts.add(l10n.settings_versionApp(state.appVersion!));
  }
  if (!withServer) {
    // Nothing to ask: the data is answered on this device.
  } else if (state.serverVersion != null) {
    parts.add(l10n.settings_versionServer(state.serverVersion!));
  } else if (state.versionsLoaded) {
    parts.add(l10n.settings_versionServerUnavailable);
  }
  return parts.isEmpty ? '…' : parts.join(' · ');
}

/// The drawer of the home page: who is signed in, then every destination and
/// setting on one level — Security, the three settings (language,
/// appearance, home tab), Terms & privacy — and the versions at the bottom.
/// The settings open their picker straight from here: a page holding three
/// rows was one tap too many.
///
/// The [SettingsCubit] lives as long as the drawer is open: built when it
/// opens, it asks the server for its version each time, as the settings page
/// did.
class HomeDrawer extends StatelessWidget {
  const HomeDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SettingsCubit(context.read<SettingsRepository>()),
      child: Drawer(
          backgroundColor: context.homl.card, child: const _DrawerContent()),
    );
  }
}

class _DrawerContent extends StatelessWidget {
  const _DrawerContent();

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    // Read-only identity line under the logo (the login username is the
    // account email).
    final email = context.select<HomeCubit, String>((c) => c.state.username);
    final settings = context.watch<SettingsCubit>().state;
    final muted = context.homl.ink.withValues(alpha: 0.5);
    final local = LocalMode.enabled;

    return BlocListener<SettingsCubit, SettingsState>(
      listenWhen: (previous, current) =>
          current.errorModal != null &&
          previous.errorModal != current.errorModal,
      listener: (context, state) {
        final settingsCubit = context.read<SettingsCubit>();
        showToast(context, state.errorModal!.localize(localization),
                duration: const Duration(seconds: 5))
            .closed
            .then((_) => settingsCubit.endModal());
      },
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          // Deliberately NOT a DrawerHeader: that widget hardcodes a 161px
          // height and adds the status bar inset to its top padding, so the
          // leftover space (and any Spacer in it) differed between mobile and
          // web. This sizes to its content instead, keeping the logo/email
          // gap identical everywhere, and insets the status bar itself.
          Container(
            padding: EdgeInsets.fromLTRB(
                12, 10 + MediaQuery.paddingOf(context).top, 4, 16),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(
                      color: context.homl.ink.withValues(alpha: 0.08),
                      width: 1)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // The bare two-tone hash, as large as the tag-input
                    // button.
                    const HomlLogo(size: 51),
                    const SizedBox(width: 12),
                    const Text(
                      'HOML',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    IconButton(
                        iconSize: 18,
                        icon: const FaIcon(FontAwesomeIcons.xmark),
                        onPressed: () {
                          Navigator.pop(context);
                        }),
                  ],
                ),
                // Matches what the old Spacer resolved to on mobile, which
                // is where this header already looked right.
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    local ? localization.localMode_drawerIdentity : email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                ),
              ],
            ),
          ),
          _DrawerListTile(
            title: localization.account,
            icon: Icons.shield_outlined,
            onTap: () {
              Navigator.of(context)
                  .push(AccountPage.route(context.read<HomeCubit>()));
            },
          ),
          // Ticked: the data lives on this device. Either way, a tap asks
          // first, then moves it (local_switch.dart).
          ListTile(
            key: const Key('drawer_localMode'),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            minLeadingWidth: 32,
            leading: const Icon(Icons.smartphone_outlined, size: 22),
            title: Text(localization.localMode_drawerTitle),
            subtitle: Text(local
                ? localization.localMode_drawerOn
                : localization.localSwitch_drawerOff),
            trailing: Checkbox(
                value: local, onChanged: (_) => _switchLocalMode(context)),
            onTap: () => _switchLocalMode(context),
          ),
          _DrawerListTile(
            title: localization.settings_language,
            icon: Icons.translate,
            onTap: () {
              Navigator.push(context, LanguageDialog.route(context));
            },
          ),
          _DrawerListTile(
            title: localization.settings_appearance,
            subtitle: appearanceLabel(
                localization,
                context.watch<AppCubit>().state.themeMode,
                context.watch<AppCubit>().state.colorTheme),
            icon: Icons.contrast,
            onTap: () {
              Navigator.push(context, AppearanceDialog.route(context));
            },
          ),
          _DrawerListTile(
            title: localization.settings_homeTab,
            subtitle: settings.settings?.defaultScreen ?? false
                ? localization.nav_add
                : localization.nav_search,
            icon: Icons.home_outlined,
            onTap: () {
              Navigator.push(context, HomeTabDialog.route(context));
            },
          ),
          _DrawerListTile(
            title: localization.legal_title,
            icon: Icons.description_outlined,
            onTap: () {
              Navigator.of(context).push(LegalPage.route());
            },
          ),
          // Facts, not a destination: no chevron, no tap. The address too:
          // the login screen is the only other place that shows which server
          // this is.
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: context.homl.ink.withValues(alpha: 0.08)),
          ),
          _DrawerListTile(
            title: localization.settings_about,
            subtitle: local
                ? '${versionSummary(localization, settings, withServer: false)}'
                    '\n${localization.localMode_about}'
                : '${versionSummary(localization, settings)}'
                    '\n${displayServerAddress(ServerAddress.current)}',
            icon: Icons.info_outline,
          ),
        ],
      ),
    );
  }
}

/// Drawer entry: identical layout for every destination (icon, label,
/// chevron), rounded highlight. A setting shows its current value under the
/// label; an entry without [onTap] only informs, and has no chevron.
class _DrawerListTile extends StatelessWidget {
  const _DrawerListTile(
      {required this.title, required this.icon, this.subtitle, this.onTap});

  final String title;
  final String? subtitle;
  final IconData icon;
  final void Function()? onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minLeadingWidth: 32,
      leading: Icon(icon, size: 22),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: onTap == null
          ? null
          : Icon(Icons.chevron_right,
              size: 20, color: context.homl.ink.withValues(alpha: 0.3)),
      onTap: onTap,
    );
  }
}

/// The "Without a server" row: on with an account, off without one.
void _switchLocalMode(BuildContext context) {
  if (LocalMode.enabled) {
    leaveDevice(context);
  } else {
    moveAccountToDevice(context);
  }
}
