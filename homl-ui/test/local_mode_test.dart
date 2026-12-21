import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homl/data/local/local_server.dart';
import 'package:homl/data/repositories/api.dart';
import 'package:homl/data/repositories/users.repository.dart';
import 'package:homl/data/store/blob_store.dart';
import 'package:homl/data/store/local_store.dart';
import 'package:homl/data/sync/outbox.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/server_reachability.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/home/view/local_switch.dart';
import 'package:homl/pages/login/view/local_mode_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// The network side: any request reaching it is a test failure.
class _NoNetwork implements HttpClientAdapter {
  int calls = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls++;
    throw DioException.connectionError(
        requestOptions: options, reason: 'no network in this test');
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storageChannel =
      MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late Map<String, String> storage;
  late _NoNetwork network;
  late Api api;
  late UsersRepository users;
  late MemoryBlobStore blobs;

  setUp(() {
    storage = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, (call) async {
      final args = (call.arguments as Map?)?.cast<String, dynamic>();
      switch (call.method) {
        case 'read':
          return storage[args!['key'] as String];
        case 'write':
          storage[args!['key'] as String] = args['value'] as String;
          return null;
        case 'delete':
          storage.remove(args!['key'] as String);
          return null;
        case 'containsKey':
          return storage.containsKey(args!['key'] as String);
      }
      return null;
    });
    LocalMode.setForTesting(false);
    ServerReachability.instance.reset();
    LocalStore.instance = LocalStore.inMemory();
    Outbox.resetForTesting();
    blobs = MemoryBlobStore();
    LocalServer.instance = LocalServer(LocalDataFile(blobs));

    network = _NoNetwork();
    api = Api.internal(
        baseUrlOverride: 'https://api.test', initFromStorage: false);
    api.api.httpClientAdapter = network;
    users = UsersRepository(api: api);
  });

  tearDown(() {
    LocalMode.setForTesting(false);
    api.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  test('starting without a server opens the device data, signed in', () async {
    final statuses = <AuthenticationStatus>[];
    final subscription = api.status.listen(statuses.add);

    await users.useWithoutServer(Language.de);
    await Future<void>.delayed(Duration.zero);

    // The splash first, as on every start.
    expect(statuses,
        [AuthenticationStatus.unknown, AuthenticationStatus.authenticated]);
    expect(LocalMode.enabled, isTrue);
    expect(storage['localMode'], 'true');
    // Online for good: no "server unreachable", nothing pending.
    expect(ServerReachability.instance.value, Reachability.online);

    final settings = await api.api.get('/settings');
    expect(settings.data['language'], 'de');
    expect(network.calls, 0);

    await subscription.cancel();
  });

  test('erasing the device data goes back to the network, signed out',
      () async {
    await users.useWithoutServer(Language.en);
    await api.api.post('/events',
        data: {'date': '2026-07-05T00:00:00Z', 'tagsId': <int>[]});
    final statuses = <AuthenticationStatus>[];
    final subscription = api.status.listen(statuses.add);

    await users.eraseLocalData();
    await Future<void>.delayed(Duration.zero);

    expect(statuses,
        [AuthenticationStatus.unknown, AuthenticationStatus.localDataErased]);
    expect(LocalMode.enabled, isFalse);
    expect(storage, isNot(contains('localMode')));
    expect(await LocalServer.instance.hasData(), isFalse);
    expect(ServerReachability.instance.value, isNot(Reachability.online));
    // Requests go to the network again, where there is no session yet.
    expect(api.api.httpClientAdapter, same(network));
    await expectLater(api.api.get('/events'), throwsA(isA<DioException>()));

    await subscription.cancel();
  });

  test('a later start finds the same data', () async {
    await users.useWithoutServer(Language.en);
    await api.api.post('/events',
        data: {'date': '2026-07-05T00:00:00Z', 'tagsId': <int>[]});

    // The language only seeds a fresh account.
    await users.useWithoutServer(Language.fr);
    final events = await api.api.get('/events');
    expect(events.data, hasLength(1));
    expect((await api.api.get('/settings')).data['language'], 'en');
  });

  test('data that cannot be opened is replaced only on request', () async {
    await users.useWithoutServer(Language.en);
    await api.api.post('/events',
        data: {'date': '2026-07-05T00:00:00Z', 'tagsId': <int>[]});
    // Its key gone, as after a restore from a backup.
    storage.remove('localDataKey');
    LocalServer.instance = LocalServer(LocalDataFile(blobs));

    await expectLater(users.useWithoutServer(Language.en),
        throwsA(isA<LocalDataUnreadable>()));

    await users.useWithoutServer(Language.en, startOver: true);
    expect((await api.api.get('/events')).data, isEmpty);
  });

  group('the warning before starting', () {
    Future<Future<bool>> open(WidgetTester tester,
        {Future<bool> Function(BuildContext)? show}) async {
      late Future<bool> result;
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                result = (show ?? LocalModeDialog.show).call(context),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return Future.value(result);
    }

    testWidgets('says the data is the user\'s to keep safe', (tester) async {
      await open(tester);

      expect(find.textContaining('this phone only'), findsOneWidget);
      expect(find.textContaining('You are responsible'), findsOneWidget);
      expect(find.textContaining('Export it regularly'), findsOneWidget);
    });

    testWidgets('starts only once the user ticked the box', (tester) async {
      final result = await open(tester);

      final start = find.widgetWithText(TextButton, 'Start');
      expect(tester.widget<TextButton>(start).onPressed, isNull);

      await tester.tap(find.byKey(const Key('localMode_understood')));
      await tester.pump();
      await tester.tap(start);
      await tester.pumpAndSettle();

      expect(await result, isTrue);
    });

    testWidgets('from an account, says the account stays', (tester) async {
      await open(tester,
          show: (context) => LocalModeDialog.show(context, fromAccount: true));

      expect(find.textContaining('Your account goes on without a server'),
          findsOneWidget);
      expect(find.textContaining('Your account on the server stays as it is'),
          findsOneWidget);
      expect(find.textContaining('You are responsible'), findsOneWidget);
    });

    testWidgets('leaving says where the data goes', (tester) async {
      final result = await open(tester, show: LeaveLocalModeDialog.show);

      expect(find.textContaining('added to it, without duplicates'),
          findsOneWidget);
      await tester.tap(find.byKey(const Key('localSwitch_leave')));
      await tester.pumpAndSettle();

      expect(await result, isTrue);
    });

    testWidgets('cancel goes ahead with nothing', (tester) async {
      final result = await open(tester);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(await result, isFalse);
    });
  });
}
