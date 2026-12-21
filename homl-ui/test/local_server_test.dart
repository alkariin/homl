import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homl/data/local/local_server.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/repositories/api.dart';
import 'package:homl/data/repositories/categories.repository.dart';
import 'package:homl/data/repositories/data_transfer.repository.dart';
import 'package:homl/data/repositories/events.repository.dart';
import 'package:homl/data/repositories/settings.repository.dart';
import 'package:homl/data/repositories/tags.repository.dart';
import 'package:homl/data/store/blob_store.dart';
import 'package:homl/data/store/local_store.dart';
import 'package:homl/data/sync/offline_writes.dart';
import 'package:homl/data/sync/outbox.dart';
import 'package:homl/data/sync/sync_engine.dart';
import 'package:homl/data/transfer/export_file.dart';
import 'package:homl/helpers/e2ee.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/server_reachability.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storageChannel =
      MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late Map<String, String> storage;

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
    ServerReachability.instance.reset();
    LocalStore.instance = LocalStore.inMemory();
    Outbox.resetForTesting();
    E2ee().lock();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  group('the server', () {
    late MemoryBlobStore blobs;
    late LocalServer server;

    setUp(() async {
      blobs = MemoryBlobStore();
      server = LocalServer(LocalDataFile(blobs));
      await server.open(language: 'en');
    });

    test('keeps its data sealed on the device, for the next start', () async {
      final created = await server
          .handle('POST', '/tags', {'tag': 'Football', 'idCategory': 3});
      expect(created.status, 201);

      // Sealed: the name is nowhere in clear.
      expect(String.fromCharCodes(blobs.entries['local.bin']!),
          isNot(contains('Football')));
      expect(storage, contains('localDataKey'));

      final restarted = LocalServer(LocalDataFile(blobs));
      final categories = await restarted.handle('GET', '/categories', null);
      final others = (categories.body as List).last as Map;
      expect((others['tags'] as List).single['tag'], 'Football');
    });

    test('a refused write changes nothing', () async {
      await server
          .handle('POST', '/tags', {'tag': 'Football', 'idCategory': 3});
      final before = await server.handle('GET', '/categories', null);

      final refused = await server
          .handle('POST', '/tags', {'tag': 'football', 'idCategory': 3});
      expect(refused.status, 409);
      expect((refused.body as Map)['error']['code'], 'TAG_NAME_CONFLICT');

      final after = await server.handle('GET', '/categories', null);
      expect(after.body, before.body);
      expect(after.etag, before.etag);
    });

    test('a write it cannot save is undone', () async {
      final failing = _FailingBlobStore(blobs);
      final fragile = LocalServer(LocalDataFile(failing));
      failing.failWrites = true;

      final answer = await fragile
          .handle('POST', '/tags', {'tag': 'Football', 'idCategory': 3});
      expect(answer.status, 500);

      failing.failWrites = false;
      final categories = await fragile.handle('GET', '/categories', null);
      expect(((categories.body as List).last as Map)['tags'], isEmpty);
    });

    test('answers 304 to a copy that is still current', () async {
      final first = await server.handle('GET', '/events', null);
      final again =
          await server.handle('GET', '/events', null, ifNoneMatch: first.etag);
      expect(again.status, 304);
      expect(again.body, isNull);

      await server.handle('POST', '/events',
          {'date': '2026-07-05T00:00:00Z', 'tagsId': <int>[]});
      final changed =
          await server.handle('GET', '/events', null, ifNoneMatch: first.etag);
      expect(changed.status, 200);
      expect(changed.body, hasLength(1));
    });

    test('has no account routes', () async {
      for (final (method, path) in [
        ('POST', '/login'),
        ('GET', '/sessions'),
        ('POST', '/e2ee/migrate'),
        ('DELETE', '/account'),
      ]) {
        final answer = await server.handle(method, path, {});
        expect(answer.status, 404, reason: path);
        expect((answer.body as Map)['error']['code'], 'NO_SERVER');
      }
    });

    test('data it cannot open stays as it is', () async {
      storage.remove('localDataKey');
      final reopened = LocalServer(LocalDataFile(blobs));
      final answer = await reopened.handle('GET', '/events', null);
      expect(answer.status, 500);
      expect(blobs.entries, contains('local.bin'));
      await expectLater(
          reopened.open(language: 'en'), throwsA(isA<LocalDataUnreadable>()));
    });

    test('erasing deletes the data and its key', () async {
      await server.erase();
      expect(blobs.entries, isEmpty);
      expect(storage, isNot(contains('localDataKey')));
      expect(await server.hasData(), isFalse);
    });
  });

  group('the app on it', () {
    late Api api;
    late EventsRepository events;
    late CategoriesRepository categories;
    late TagsRepository tags;

    setUp(() async {
      final server = LocalServer.inMemory();
      await server.open(language: 'en');
      api = Api.internal(baseUrlOverride: '', initFromStorage: false);
      api.api.httpClientAdapter = LocalServerAdapter(server);
      api.useLocalServer();
      SyncEngine.instance = SyncEngine(api: api);
      events = EventsRepository(api: api);
      categories = CategoriesRepository(api: api);
      tags = TagsRepository(api: api);
    });

    tearDown(() {
      api.dispose();
      events.dispose();
    });

    Future<Category> named(String name) async =>
        (await categories.getCategories())
            .firstWhere((category) => category.category == name);

    test('counts as online: nothing ever waits in the outbox', () async {
      expect(ServerReachability.instance.value, Reachability.online);

      final others = await named('Others');
      final football = await tags.createTag('football', others.id);
      final outcome = await events.createEvent(
          description: 'match', date: DateTime(2026, 7, 5), tagsId: [football]);

      expect(outcome, WriteOutcome.sent);
      expect(Outbox.instance.currentCounts.total, 0);
      final saved = (await events.getEvents()).single;
      expect(saved.description, 'match');
      expect(saved.isPending, isFalse);
      expect(saved.tags.map((tag) => tag.tag), ['Football', 'July', '2026']);
    });

    test('the repositories read the refusals as from a server', () async {
      final others = await named('Others');
      await tags.createTag('Football', others.id);
      await expectLater(tags.createTag('FOOTBALL', others.id),
          throwsA(isA<TagNameConflictFailure>()));

      final work = await categories.createCategory('Work', '#123456');
      await tags.createTag('Football', work);
      await expectLater(categories.deleteCategory(work, moveTags: true),
          throwsA(isA<CategoryTagNameConflictFailure>()));
    });

    test('settings are kept on the device', () async {
      final settingsRepository = SettingsRepository(api: api);
      final settings = await settingsRepository.getSettings();
      expect(settings!.language, Language.en);
      expect(settings.isE2eeEnabled, isFalse);

      await settingsRepository
          .setSettings(settings.copyWith(language: Language.fr));
      expect((await settingsRepository.getSettings())!.language, Language.fr);
      settingsRepository.dispose();
    });

    test('an export file comes in, and goes out the same', () async {
      final transfer = DataTransferRepository(
          categoriesRepository: categories,
          tagsRepository: tags,
          eventsRepository: events);
      final file = ExportFile.fromJson({
        'format': 'homl-export',
        'version': 1,
        'exportedAt': '2026-10-17T10:00:00.000Z',
        'categories': [
          {
            'name': 'Persons',
            'color': '#60ccff',
            'kind': 'person',
            'tags': [
              {
                'name': 'Alice',
                'synonyms': ['Ali']
              },
            ],
          },
        ],
        'events': [
          {
            'date': '2026-07-05',
            'endDate': '2026-07-09',
            'description': 'holidays',
            'tags': [
              {'category': 'Persons', 'tag': 'Ali'}
            ],
          },
        ],
      });

      final report = await transfer.import(file);
      expect(report.eventsCreated, 1);
      // Again: nothing new.
      final again = await transfer.import(file);
      expect(again.eventsCreated, 0);
      expect(again.eventsExisting, 1);

      final saved = (await events.getEvents()).single;
      expect(saved.description, 'holidays');
      expect(saved.endDate, DateTime.utc(2026, 7, 9));
      expect(saved.tags.map((tag) => tag.tag), ['Ali', 'July', '2026']);

      final exported = ExportFile.fromJson(
          jsonDecode(utf8.decode(await transfer.export()))
              as Map<String, dynamic>);
      expect(exported.events.single.description, 'holidays');
    });
  });
}

/// A blob store whose writes fail on demand.
class _FailingBlobStore implements BlobStore {
  _FailingBlobStore(this._inner);

  final BlobStore _inner;
  bool failWrites = false;

  @override
  Future<Uint8List?> read(String name) => _inner.read(name);

  @override
  Future<void> write(String name, Uint8List bytes) async {
    if (failWrites) throw const _DiskFull();
    await _inner.write(name, bytes);
  }

  @override
  Future<void> delete(String name) => _inner.delete(name);
}

class _DiskFull implements Exception {
  const _DiskFull();
}
