import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:homl/data/models/settings.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/localizations.dart';
import 'package:homl/helpers/theme.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/app/bloc/app_cubit.dart';
import 'package:homl/pages/home/bloc/home_cubit.dart';
import 'package:homl/pages/home/view/home_drawer.dart';

class MockSettingsRepository extends Mock implements SettingsRepository {}

class MockHomeCubit extends MockCubit<HomeState> implements HomeCubit {}

void main() {
  late MockSettingsRepository settingsRepository;
  late MockHomeCubit homeCubit;
  late AppCubit appCubit;

  setUp(() {
    PackageInfo.setMockInitialValues(
        appName: 'homl',
        packageName: 'ch.homl.dev',
        version: '0.8.0',
        buildNumber: '12',
        buildSignature: '');
    settingsRepository = MockSettingsRepository();
    when(() => settingsRepository.settingsStream).thenAnswer((_) =>
        Stream.value(Settings(language: Language.en, defaultScreen: true)));
    when(() => settingsRepository.getServerVersion())
        .thenAnswer((_) async => 'v0.8.0');
    homeCubit = MockHomeCubit();
    whenListen(homeCubit, const Stream<HomeState>.empty(),
        initialState: HomeState.initial('user@example.com'));
    appCubit = AppCubit(Language.en, settingsRepository);
  });

  tearDown(() => appCubit.close());

  Future<void> openDrawer(WidgetTester tester) async {
    // Tall enough for every row: the list builds only what it shows.
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scaffold = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(RepositoryProvider<SettingsRepository>.value(
      value: settingsRepository,
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AppCubit>.value(value: appCubit),
          BlocProvider<HomeCubit>.value(value: homeCubit),
        ],
        child: MaterialApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(key: scaffold, drawer: const HomeDrawer()),
        ),
      ),
    ));
    scaffold.currentState!.openDrawer();
    await tester.pumpAndSettle();
  }

  testWidgets('the settings sit in the drawer, next to Security and Terms',
      (tester) async {
    await openDrawer(tester);

    expect(find.text('user@example.com'), findsOneWidget);
    // One level: the destinations and the settings side by side, each
    // setting with its current value.
    for (final label in [
      'Security',
      'Language',
      'Appearance',
      'Home screen',
      'Terms & privacy',
    ]) {
      expect(find.widgetWithText(ListTile, label), findsOneWidget,
          reason: label);
    }
    expect(find.text('System default'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);

    // The versions close the list, as facts: no chevron.
    final about = find.widgetWithText(ListTile, 'About');
    expect(find.textContaining('App 0.8.0+12 · Server v0.8.0'), findsOneWidget);
    expect(tester.widget<ListTile>(about).trailing, isNull);
    expect(tester.widget<ListTile>(about).onTap, isNull);

    // With a server: the no-server mode is offered, off.
    final localMode = find.byKey(const Key('drawer_localMode'));
    expect(
        find.descendant(of: localMode, matching: find.text('Without a server')),
        findsOneWidget);
    expect(
        tester
            .widget<Checkbox>(
                find.descendant(of: localMode, matching: find.byType(Checkbox)))
            .value,
        isFalse);
  });

  testWidgets('without a server: the device, no server version',
      (tester) async {
    LocalMode.setForTesting(true);
    addTearDown(() => LocalMode.setForTesting(false));
    await openDrawer(tester);

    expect(find.text('On this device only'), findsOneWidget);
    expect(find.text('user@example.com'), findsNothing);
    final localMode = find.byKey(const Key('drawer_localMode'));
    expect(
        tester
            .widget<Checkbox>(
                find.descendant(of: localMode, matching: find.byType(Checkbox)))
            .value,
        isTrue);
    expect(find.textContaining('App 0.8.0+12'), findsOneWidget);
    expect(find.textContaining('Server'), findsNothing);
    expect(find.textContaining('No server: the data lives on this device'),
        findsOneWidget);
  });

  testWidgets('the appearance shows the colors when they are not plain',
      (tester) async {
    // Applied at once; the save on this device is not awaited (no secure
    // storage here).
    unawaited(appCubit.updateColorTheme(ColorTheme.ivory));
    await openDrawer(tester);

    expect(find.text('System default · Ivory'), findsOneWidget);
  });

  testWidgets('a setting opens its picker straight from the drawer',
      (tester) async {
    await openDrawer(tester);

    await tester.tap(find.text('Home screen'));
    await tester.pumpAndSettle();

    expect(find.text('Select home screen'), findsOneWidget);
  });
}
