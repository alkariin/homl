import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homl/data/local/local_server.dart';
import 'package:homl/data/local/local_transfer.dart';
import 'package:homl/data/repositories/api.dart';
import 'package:homl/data/repositories/categories.repository.dart';
import 'package:homl/data/repositories/data_transfer.repository.dart';
import 'package:homl/data/repositories/events.repository.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/data/repositories/tags.repository.dart';
import 'package:homl/data/repositories/users.repository.dart';
import 'package:homl/data/store/blob_store.dart';
import 'package:homl/data/store/local_store.dart';
import 'package:homl/data/sync/outbox.dart';
import 'package:homl/data/sync/sync_engine.dart';
import 'package:homl/helpers/e2ee.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/server_reachability.dart';

/// The account's server, for these tests: a [LocalServer] of its own, so
/// it answers with the backend's rules, plus `/logout` and an E2EE switch.
class _Remote implements HttpClientAdapter {
  _Remote(this.server) : _inner = LocalServerAdapter(server);

  final LocalServer server;
  final LocalServerAdapter _inner;
  final List<String> calls = [];

  /// The account says it is end-to-end encrypted.
  bool e2ee = false;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls.add('${options.method} ${options.uri.path}');
    if (options.uri.path == '/logout') return ResponseBody.fromString('', 204);
    if (e2ee && options.uri.path == '/settings') {
      final answer = await server.handle('GET', '/settings', null);
      return ResponseBody.fromString(
          jsonEncode({...answer.body as Map, 'isE2eeEnabled': true}), 200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          });
    }
    return _inner.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) {}
}

/// A refresh token whose `user_id` claim names [account].
String _refreshTokenOf(int account) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'user_id': account})}.signature';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storageChannel =
      MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late Map<String, String> storage;
  late LocalServer device;
  late LocalServer remoteServer;
  late _Remote remote;
  late Api api;
  late SettingsRepository settings;
  late EventsRepository events;
  late LocalTransfer transfer;
  late UsersRepository users;

  setUp(() async {
    storage = {'refreshToken': _refreshTokenOf(7)};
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
        case 'readAll':
          return storage;
      }
      return null;
    });
    LocalMode.setForTesting(false);
    ServerReachability.instance.reset();
    LocalStore.instance = LocalStore.inMemory();
    Outbox.resetForTesting();
    E2ee().lock();

    device = LocalServer(LocalDataFile(MemoryBlobStore()));
    LocalServer.instance = device;
    remoteServer = LocalServer.inMemory();
    await remoteServer.open(language: 'fr');
    remote = _Remote(remoteServer);

    api = Api.internal(
        baseUrlOverride: 'https://api.test', initFromStorage: false);
    api.api.httpClientAdapter = remote;
    api.accessToken = 'access';
    SyncEngine.instance = SyncEngine(api: api);
    settings = SettingsRepository(api: api);
    events = EventsRepository(api: api);
    transfer = LocalTransfer(
      api: api,
      categoriesRepository: CategoriesRepository(api: api),
      tagsRepository: TagsRepository(api: api),
      eventsRepository: events,
      settingsRepository: settings,
    );
    users = UsersRepository(api: api);
  });

  tearDown(() {
    LocalMode.setForTesting(false);
    api.dispose();
    events.dispose();
    settings.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  /// Writes [count] events with a tag straight into [server].
  Future<void> fill(LocalServer server, {required String tag}) async {
    final created = await server.handle('POST', '/tags', {
      'tag': tag,
      'idCategory': 3,
    });
    final id = (created.body as Map)['id'];
    await server.handle('POST', '/events', {
      'date': '2026-07-05T00:00:00Z',
      'description': 'match',
      'tagsId': [id],
    });
    await server.handle('POST', '/events', {
      'date': '2026-08-01T00:00:00Z',
      'endDate': '2026-08-10T00:00:00Z',
      'description': 'holidays',
      'tagsId': <int>[],
    });
  }

  List<String> descriptions(LocalAnswer answer) => [
        for (final event in answer.body as List)
          (event as Map)['description'] as String
      ];

  group('from an account to this device', () {
    test('copies the data, ends the session, opens the device data', () async {
      await fill(remoteServer, tag: 'Football');
      await settings.getSettings();
      final statuses = <AuthenticationStatus>[];
      // Past the unknown every subscription starts with.
      final subscription = api.status.skip(1).listen(statuses.add);

      final report = await transfer.moveToDevice();
      await Future<void>.delayed(Duration.zero);

      expect(report.eventsCreated, 2);
      expect(LocalMode.enabled, isTrue);
      expect(storage['localMode'], 'true');
      // Signed out of the server, which keeps the account as it was.
      expect(remote.calls, contains('POST /logout'));
      expect(storage, isNot(contains('refreshToken')));
      expect(api.accessToken, isNull);
      expect(descriptions(await remoteServer.handle('GET', '/events', null)),
          ['holidays', 'match']);
      // Through unknown: the app is signed in already, and the same status
      // twice in a row would not navigate.
      expect(statuses,
          [AuthenticationStatus.unknown, AuthenticationStatus.authenticated]);

      // The device has it all, in the account's language.
      final copied = await device.handle('GET', '/events', null);
      expect(descriptions(copied), ['holidays', 'match']);
      final holidays = (copied.body as List).first as Map;
      expect(holidays['endDate'], '2026-08-10T00:00:00Z');
      expect((await device.handle('GET', '/settings', null)).body,
          containsPair('language', 'fr'));
      // From now on, nothing reaches the server.
      final before = remote.calls.length;
      await api.api.get('/events');
      expect(remote.calls, hasLength(before));
      expect(ServerReachability.instance.value, Reachability.online);

      await subscription.cancel();
    });

    test('waits for the server, changing nothing', () async {
      ServerReachability.instance.markOffline();

      await expectLater(
          transfer.moveToDevice(),
          throwsA(isA<ImportUnavailableFailure>()
              .having((f) => f.pendingChanges, 'pendingChanges', isFalse)));

      expect(LocalMode.enabled, isFalse);
      expect(storage['refreshToken'], _refreshTokenOf(7));
      expect(api.accessToken, 'access');
      expect(await device.hasData(), isFalse);
    });

    test('adds to device data already there, without doubles', () async {
      await fill(remoteServer, tag: 'Football');
      await fill(device, tag: 'Football');
      await settings.getSettings();

      final report = await transfer.moveToDevice();

      expect(report.eventsCreated, 0);
      expect(report.eventsExisting, 2);
      expect(descriptions(await device.handle('GET', '/events', null)),
          hasLength(2));
    });
  });

  group('from this device to an account', () {
    setUp(() async {
      await device.open(language: 'en');
      await fill(device, tag: 'Hiking');
    });

    test('goes to the first account signed in after leaving, only', () async {
      expect(await LocalTransfer.pendingForSignedInAccount(), isFalse);

      await LocalTransfer.markForNextAccount();
      expect(await LocalTransfer.waitingForAccount(), isTrue);
      expect(await LocalTransfer.pendingForSignedInAccount(), isTrue);
      expect(storage['localTransfer'], '7');
      expect(await LocalTransfer.pendingForSignedInAccount(), isTrue);

      // Another account on the same device never gets it.
      storage['refreshToken'] = _refreshTokenOf(8);
      expect(await LocalTransfer.pendingForSignedInAccount(), isFalse);
    });

    test('adds the device data to the account, then erases it', () async {
      await LocalTransfer.markForNextAccount();
      expect(await LocalTransfer.pendingForSignedInAccount(), isTrue);
      final steps = <(int, int)>[];

      final result = await transfer.moveToAccount(
          onProgress: (done, total) => steps.add((done, total)));

      expect(result.keptOnDevice, isFalse);
      expect(result.report.eventsCreated, 2);
      expect(steps.last, (3, 3));
      final moved = await remoteServer.handle('GET', '/events', null);
      expect(descriptions(moved), ['holidays', 'match']);
      final match = (moved.body as List).last as Map;
      expect([for (final tag in match['tags'] as List) tag['tag']],
          ['Hiking', 'July', '2026']);

      expect(await device.hasData(), isFalse);
      expect(storage, isNot(contains('localTransfer')));
      expect(await LocalTransfer.pendingForSignedInAccount(), isFalse);
    });

    test('waits while the server is out of reach', () async {
      await LocalTransfer.markForNextAccount();
      await LocalTransfer.pendingForSignedInAccount();
      ServerReachability.instance.markOffline();

      await expectLater(
          transfer.moveToAccount(), throwsA(isA<ImportUnavailableFailure>()));

      expect(await device.hasData(), isTrue);
      expect(storage['localTransfer'], '7');
    });

    test('never writes in clear into an encrypted account', () async {
      remote.e2ee = true;
      await LocalTransfer.markForNextAccount();
      await LocalTransfer.pendingForSignedInAccount();

      await expectLater(
          transfer.moveToAccount(), throwsA(isA<ImportUnavailableFailure>()));

      expect(remote.calls.where((call) => !call.startsWith('GET')), isEmpty);
      expect(await device.hasData(), isTrue);
    });

    test('leaving the mode keeps the data for the next account', () async {
      LocalMode.setForTesting(true);
      api.useLocalServer();
      final statuses = <AuthenticationStatus>[];
      final subscription = api.status.listen(statuses.add);

      await users.leaveLocalMode();
      await Future<void>.delayed(Duration.zero);

      expect(LocalMode.enabled, isFalse);
      expect(statuses, contains(AuthenticationStatus.unauthenticated));
      expect(api.api.httpClientAdapter, same(remote));
      expect(storage['localTransfer'], 'next');
      expect(await device.hasData(), isTrue);

      // Back to the device instead: nothing waits any more.
      await users.useWithoutServer(Language.en);
      expect(storage, isNot(contains('localTransfer')));
      expect(descriptions(await device.handle('GET', '/events', null)),
          hasLength(2));

      await subscription.cancel();
    });
  });
}
