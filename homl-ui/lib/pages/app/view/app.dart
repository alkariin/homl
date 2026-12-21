import 'dart:async';
import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:homl/helpers/localizations.dart';
import 'package:homl/l10n/app_localizations.dart';

import 'package:homl/components/biometric_dialog.dart';
import 'package:homl/components/pin_dialog.dart';
import 'package:homl/helpers/app_message.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/helpers/toast.dart';
import 'package:homl/pages/app/bloc/app_cubit.dart';
import 'package:homl/pages/e2ee/view/e2ee_restore_page.dart';
import 'package:homl/pages/home/view/home.dart';
import 'package:homl/pages/login/bloc/login_cubit.dart';
import 'package:homl/pages/login/view/login.dart';
import 'package:homl/pages/splash/view/splash_page.dart';
import 'package:homl/services/authentication/bloc/authentication_cubit.dart';
import 'package:homl/data/repositories/api.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/data/repositories/users.repository.dart';
import 'package:homl/data/sync/outbox.dart';
import 'package:homl/data/sync/sync_engine.dart';

class App extends StatefulWidget {
  /// The appearance saved on this device, read before the first frame.
  final ThemeMode themeMode;
  final ColorTheme colorTheme;

  const App(
      {this.themeMode = ThemeMode.system,
      this.colorTheme = ColorTheme.plain,
      super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final UsersRepository _usersRepository;
  late final SettingsRepository _settingsRepository;
  late final Api _apiInstance;

  @override
  void initState() {
    super.initState();
    _apiInstance = Api();
    _usersRepository = UsersRepository();
    _settingsRepository = SettingsRepository();
  }

  @override
  void dispose() {
    _apiInstance.dispose();
    _settingsRepository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final defaultLanguage =
        stringToLanguage(PlatformDispatcher.instance.locale.languageCode);

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<UsersRepository>.value(value: _usersRepository),
        RepositoryProvider<SettingsRepository>.value(
            value: _settingsRepository),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => AuthenticationCubit(_settingsRepository)),
          BlocProvider(create: (_) => LoginCubit(_usersRepository)),
          BlocProvider(
              create: (_) => AppCubit(defaultLanguage, _settingsRepository,
                  themeMode: widget.themeMode, colorTheme: widget.colorTheme)),
        ],
        child: AppView(_apiInstance),
      ),
    );
  }
}

class AppView extends StatefulWidget {
  final Api _apiInstance;

  const AppView(this._apiInstance, {super.key});

  @override
  State<AppView> createState() => _AppViewState();
}

class _AppViewState extends State<AppView> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  NavigatorState get _navigator => _navigatorKey.currentState!;

  /// The messenger sits above the navigator, so toasts have to be cleared by
  /// hand when the user goes somewhere else.
  late final _toastObserver = ToastRouteObserver(_scaffoldMessengerKey);

  /// Guards against stacking a second biometric dialog when a failed retry
  /// re-emits biometricCheck while the dialog is still shown.
  bool _biometricDialogShown = false;

  /// Holds navigation away from the splash until its logo reveal has played
  /// out. The reveal starts on the first rendered frame (see SplashPage) and
  /// runs 1250ms, so the delay counts from that frame, not from app start.
  /// Already complete for every later auth transition, so awaiting it then is
  /// a no-op.
  final Completer<void> _minSplash = Completer<void>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The changes made offline go out whenever the server answers.
    SyncEngine.instance.start();
    unawaited(Outbox.instance.warmUp());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 1350))
          .then((_) => _minSplash.complete());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Offline, the Api probes the server while the app is in the foreground
  /// only; coming back to it (typically: back home) looks again at once.
  /// Not on `inactive`: the fingerprint prompt makes the app inactive.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        widget._apiInstance.onAppResumed();
      case AppLifecycleState.paused:
        widget._apiInstance.onAppPaused();
      default:
        break;
    }
  }

  Future<PinAuthResult> onPinChanged(String pin) async {
    return widget._apiInstance.sendPinAuth(pin);
  }

  /// Without a server, a forgotten PIN or a fingerprint that no longer
  /// works leaves one way back in: erasing the device data, once confirmed.
  Future<void> onForgotLocalLock() async {
    final dialogContext = _navigatorKey.currentContext;
    if (dialogContext == null) return;
    final users = context.read<UsersRepository>();
    final localization = AppLocalizations.of(dialogContext)!;
    final confirmed = await showDialog<bool>(
      context: dialogContext,
      builder: (context) => AlertDialog(
        title: Text(localization.localLock_resetTitle),
        content: Text(localization.localLock_resetInfo),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(localization.global_cancel)),
          TextButton(
              key: const Key('localLock_erase'),
              style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error),
              onPressed: () => Navigator.pop(context, true),
              child: Text(localization.localMode_eraseConfirm)),
        ],
      ),
    );
    if (confirmed == true) await users.eraseLocalData();
  }

  void onReturnToLogin() {
    widget._apiInstance.cancelPinAuth();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppCubit, AppState>(builder: (context, state) {
      return MaterialApp(
        navigatorKey: _navigatorKey,
        scaffoldMessengerKey: _scaffoldMessengerKey,
        navigatorObservers: [_toastObserver],
        theme: homlTheme(colorTheme: state.colorTheme),
        darkTheme: homlTheme(
            brightness: Brightness.dark, colorTheme: state.colorTheme),
        themeMode: state.themeMode,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(state.locale.text),
        builder: (context, child) {
          return MultiBlocListener(listeners: [
            BlocListener<AppCubit, AppState>(
              listener: (context, state) {
                if (state.errorModal != null) {
                  final localization = AppLocalizations.of(context)!;
                  final appCubit = context.read<AppCubit>();
                  showToast(context, state.errorModal!.localize(localization),
                          duration: const Duration(seconds: 5))
                      .closed
                      .then((_) {
                    appCubit.endErrorModal();
                  });
                }
              },
            ),
            BlocListener<AuthenticationCubit, AuthenticationState>(
              listener: (context, state) async {
                if (state.status == AuthenticationStatus.unknown) return;
                await _minSplash.future;
                if (!context.mounted) return;
                switch (state.status) {
                  case AuthenticationStatus.authenticated:
                    _biometricDialogShown = false;
                    // get settings here if you want to remove it from authentication_bloc
                    unawaited(_navigator.pushAndRemoveUntil<void>(
                        HomePage.route(
                            context.read<LoginCubit>().state.username),
                        (route) => false));
                    break;
                  case AuthenticationStatus.unauthenticated:
                    _biometricDialogShown = false;
                    unawaited(_navigator.pushAndRemoveUntil<void>(
                        LoginPage.route(), (route) => false));
                    break;
                  case AuthenticationStatus.pinCheck:
                    // Without a server there is no login to go back to.
                    final local = LocalMode.enabled;
                    unawaited(_navigator.push(PinDialog.route(
                        context, onPinChanged,
                        returnToLogin: local ? null : onReturnToLogin,
                        forgotPin: local ? onForgotLocalLock : null)));
                    break;
                  case AuthenticationStatus.pinLocked:
                    unawaited(_navigator.pushAndRemoveUntil<void>(
                        LoginPage.route(), (route) => false));
                    // After the navigation: the route observer clears the
                    // toasts on push, and this one is about the new screen.
                    showToast(
                        context, AppLocalizations.of(context)!.login_pinLocked,
                        duration: const Duration(seconds: 5));
                    break;
                  case AuthenticationStatus.biometricCheck:
                    if (_biometricDialogShown) break;
                    _biometricDialogShown = true;
                    final local = LocalMode.enabled;
                    unawaited(_navigator.push(BiometricDialog.route(context,
                        onRetry: widget._apiInstance.retryBiometricAuth,
                        onUsePassword: local
                            ? onForgotLocalLock
                            : widget._apiInstance.cancelBiometricAuth,
                        fallbackLabel: local
                            ? AppLocalizations.of(context)!
                                .localLock_noFingerprint
                            : null)));
                    break;
                  case AuthenticationStatus.accountDeleted:
                    _biometricDialogShown = false;
                    unawaited(_navigator.pushAndRemoveUntil<void>(
                        LoginPage.route(), (route) => false));
                    // After the navigation, like pinLocked: the route observer
                    // clears the toasts on push, and this one belongs to the
                    // screen we just landed on.
                    showToast(context,
                        AppLocalizations.of(context)!.account_deleted,
                        duration: const Duration(seconds: 5));
                    break;
                  case AuthenticationStatus.localDataErased:
                    _biometricDialogShown = false;
                    unawaited(_navigator.pushAndRemoveUntil<void>(
                        LoginPage.route(), (route) => false));
                    // After the navigation, like accountDeleted.
                    showToast(context,
                        AppLocalizations.of(context)!.localMode_erased,
                        duration: const Duration(seconds: 5));
                    break;
                  case AuthenticationStatus.e2eeLocked:
                    // E2EE account without a matching local key: block the
                    // app on the restore-or-purge screen.
                    unawaited(_navigator.pushAndRemoveUntil<void>(
                        E2eeRestorePage.route(), (route) => false));
                    break;
                  case AuthenticationStatus.unknown:
                    break;
                }
              },
            ),
          ], child: child ?? const SizedBox.shrink());
        },
        onGenerateRoute: (_) => SplashPage.route(),
      );
    });
  }
}
