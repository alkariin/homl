import 'dart:convert';
import 'dart:developer';

import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' hide Category;

import 'package:homl/data/local/local_database.dart';
import 'package:homl/data/models/category.dart';
import 'package:homl/data/models/event.dart';
import 'package:homl/data/store/blob_store.dart';
import 'package:homl/data/sync/outbox.dart' show newClientId;
import 'package:homl/data/transfer/export_file.dart';
import 'package:homl/helpers/local_storage_manager.dart';

/// The no-server data could not be opened: sealed under a key that is gone,
/// or damaged. Never overwritten on its own — it may be all there is.
class LocalDataUnreadable implements Exception {}

/// The no-server data on this device: one entry (`local.bin` next to the
/// local store's), sealed with AES-256-GCM under its own random key in the
/// secure storage ([LocalStorageKey.localDataKey]). Its own key, and not the
/// local store's, on purpose: the store is a cache wiped whenever a session
/// ends or another account loads it, while this is the only copy of the
/// data.
class LocalDataFile {
  LocalDataFile(this._blobs);

  final BlobStore _blobs;
  final AesGcm _aes = AesGcm.with256bits();

  static const _name = 'local.bin';
  static const _formatVersion = 1;
  static const _nonceLength = 12;
  static const _macLength = 16;
  static final _aad = utf8.encode('local');

  Future<bool> exists() async => await _blobs.read(_name) != null;

  /// The saved data, null when there is none. Throws [LocalDataUnreadable]
  /// when it cannot be opened, and lets a storage failure through.
  Future<Map<String, dynamic>?> read() async {
    final bytes = await _blobs.read(_name);
    if (bytes == null) return null;
    final key = await _key(create: false);
    if (key == null || bytes.isEmpty || bytes.first != _formatVersion) {
      throw LocalDataUnreadable();
    }
    try {
      final box = SecretBox.fromConcatenation(bytes.sublist(1),
          nonceLength: _nonceLength, macLength: _macLength);
      final plaintext = await _aes.decrypt(box, secretKey: key, aad: _aad);
      return jsonDecode(utf8.decode(plaintext)) as Map<String, dynamic>;
    } on SecretBoxAuthenticationError {
      throw LocalDataUnreadable();
    } on FormatException {
      throw LocalDataUnreadable();
    }
  }

  /// Replaces the saved data, atomically (the blob store writes next to the
  /// target, then renames).
  Future<void> write(Map<String, dynamic> data) async {
    final key = await _key(create: true);
    final box = await _aes.encrypt(utf8.encode(jsonEncode(data)),
        secretKey: key!, aad: _aad);
    await _blobs.write(
        _name, Uint8List.fromList([_formatVersion, ...box.concatenation()]));
  }

  /// Deletes the data, key first: a file whose deletion fails is unreadable
  /// anyway.
  Future<void> erase() async {
    await LocalStorageManager.remove(LocalStorageKey.localDataKey);
    await _blobs.delete(_name);
  }

  Future<SecretKey?> _key({required bool create}) async {
    final stored =
        await LocalStorageManager.getValue(LocalStorageKey.localDataKey);
    if (stored != null) return SecretKey(base64.decode(stored));
    if (!create) return null;
    final key = await _aes.newSecretKey();
    await LocalStorageManager.setValue(
        LocalStorageKey.localDataKey, base64.encode(await key.extractBytes()));
    return key;
  }
}

/// What a route answered: a status, a JSON body (null for none) and, for
/// the two fingerprinted reads, the `ETag`.
class LocalAnswer {
  final int status;
  final Object? body;
  final String? etag;

  const LocalAnswer(this.status, [this.body, this.etag]);
}

/// The server of the no-server mode (homl-web/docs/local-mode.md): answers
/// the data routes of the API from a [LocalDatabase] saved on this device,
/// so the repositories, the screens and the export work as they do against
/// a real server. Requests run one at a time; a write answers once it is
/// saved, and one that is refused or cannot be saved leaves the data as it
/// was.
class LocalServer {
  LocalServer(this._file);

  static LocalServer instance =
      LocalServer(LocalDataFile(BlobStore.platform()));

  final LocalDataFile _file;
  LocalDatabase? _database;

  /// The data as last saved: what a refused write is put back to.
  Map<String, dynamic>? _saved;

  Future<void> _tail = Future.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Whether this device holds no-server data.
  Future<bool> hasData() => _serialized(() async {
        if (_database != null) return true;
        return _file.exists();
      });

  /// Opens the data of this device, or starts a fresh account in
  /// [language] (`en`, `fr`, `de`) when there is none. Throws
  /// [LocalDataUnreadable] for data that cannot be opened.
  Future<void> open({required String language}) =>
      _serialized(() => _load(language: language));

  /// Deletes the data of this device for good.
  Future<void> erase() => _serialized(() async {
        _database = null;
        _saved = null;
        await _file.erase();
      });

  /// How many events the data holds; null before it was opened.
  int? get eventCount => _database?.eventCount;

  /// The data of this device as an export file, read here and not through
  /// the Api: for its move into an account (local_transfer.dart), while the
  /// requests go to the network. Null when the device holds none. Throws
  /// [LocalDataUnreadable] for data that cannot be opened.
  Future<ExportFile?> snapshot() => _serialized(() async {
        if (_database == null && !await _file.exists()) return null;
        final database = await _load();
        return ExportFile.fromData(
          [for (final json in database.categories()) Category.fromJson(json)],
          [for (final json in database.events()) Event.fromJson(json)],
          exportedAt: DateTime.now(),
        );
      });

  Future<LocalDatabase> _load({String language = 'en'}) async {
    final loaded = _database;
    if (loaded != null) return loaded;
    final json = await _file.read();
    if (json != null) {
      _saved = json;
      return _database = LocalDatabase.fromJson(json);
    }
    final fresh =
        LocalDatabase.seeded(language: language, generation: newClientId());
    final saved = fresh.toJson();
    await _file.write(saved);
    _saved = saved;
    return _database = fresh;
  }

  /// Answers [method] [path] with [body], as the server would.
  /// [ifNoneMatch]: the `ETag` the caller saved with its copy.
  Future<LocalAnswer> handle(String method, String path, Object? body,
          {String? ifNoneMatch}) =>
      _serialized(() async {
        final LocalDatabase database;
        try {
          database = await _load();
        } catch (error) {
          log('Local data unavailable', name: 'LocalServer', error: error);
          return _error(500, 'INTERNAL', 'The data cannot be opened');
        }
        final json = body is Map ? Map<String, dynamic>.from(body) : null;
        try {
          return await _route(database, method.toUpperCase(), path, json,
              ifNoneMatch: ifNoneMatch);
        } on LocalRefusal catch (refusal) {
          _rollBack();
          return LocalAnswer(refusal.status, refusal.toJson());
        } catch (error) {
          log('Local write failed', name: 'LocalServer', error: error);
          _rollBack();
          return _error(500, 'INTERNAL', 'Unexpected error');
        }
      });

  void _rollBack() {
    final saved = _saved;
    _database = saved == null ? null : LocalDatabase.fromJson(saved);
  }

  /// Saves the write just made, then answers with [answer].
  Future<LocalAnswer> _commit(
      LocalDatabase database, LocalAnswer answer) async {
    database.touch();
    final saved = database.toJson();
    await _file.write(saved);
    _saved = saved;
    return answer;
  }

  static LocalAnswer _error(int status, String type, String message,
          {String? code}) =>
      LocalAnswer(
          status, LocalRefusal(status, type, message, code: code).toJson());

  static final _idRoute =
      RegExp(r'^/(categories|tags|tagGroups|events)/(\d+)$');
  static final _usageRoute = RegExp(r'^/(categories|tags)/(\d+)/usage$');

  Future<LocalAnswer> _route(
      LocalDatabase db, String method, String path, Map<String, dynamic>? body,
      {String? ifNoneMatch}) async {
    if (path.endsWith('/healthz')) {
      return const LocalAnswer(200, {'status': 'ok'});
    }
    final request = body ?? const <String, dynamic>{};

    switch ((method, path)) {
      case ('GET', '/settings'):
        return LocalAnswer(200, db.settings());
      case ('PUT', '/settings'):
        return _commit(db, LocalAnswer(200, db.putSettings(request)));
      case ('GET', '/categories'):
        return _read(db, db.categories, ifNoneMatch);
      case ('GET', '/events'):
        return _read(db, db.events, ifNoneMatch);
      case ('POST', '/categories'):
        final (:id, :created) = db.createCategory(request);
        if (!created) return LocalAnswer(200, {'id': id});
        return _commit(db, LocalAnswer(201, {'id': id}));
      case ('POST', '/tags'):
        return _commit(db, LocalAnswer(201, {'id': db.createTag(request)}));
      case ('POST', '/tagGroups'):
        return _commit(db, LocalAnswer(201, {'id': db.createGroup(request)}));
      case ('POST', '/events'):
        final (:id, :created) = db.createEvent(request);
        if (!created) return LocalAnswer(200, {'id': id});
        return _commit(db, LocalAnswer(201, {'id': id}));
    }

    final usage = _usageRoute.firstMatch(path);
    if (usage != null && method == 'GET') {
      final id = int.parse(usage[2]!);
      return LocalAnswer(
          200, usage[1] == 'tags' ? db.tagUsage(id) : db.categoryUsage(id));
    }

    final item = _idRoute.firstMatch(path);
    if (item != null) {
      final id = int.parse(item[2]!);
      void Function()? write = switch ((method, item[1])) {
        ('PATCH', 'categories') => () => db.updateCategory(id, request),
        ('DELETE', 'categories') => () => db.deleteCategory(id, request),
        ('PATCH', 'tags') => () => db.updateTag(id, request),
        ('DELETE', 'tags') => () => db.deleteTag(id, body),
        ('PATCH', 'tagGroups') => () => db.updateGroup(id, request),
        ('DELETE', 'tagGroups') => () => db.deleteGroup(id),
        ('PATCH', 'events') => () => db.updateEvent(id, request),
        ('DELETE', 'events') => () => db.deleteEvent(id),
        _ => null,
      };
      if (write != null) {
        write();
        return _commit(db, const LocalAnswer(204));
      }
    }

    // Accounts, sessions, encryption: nothing to do without a server.
    return _error(404, 'NOT_FOUND', 'Not available without a server',
        code: 'NO_SERVER');
  }

  /// A fingerprinted read: `304` with no body when the caller's copy is
  /// still current.
  static LocalAnswer _read(LocalDatabase db,
      List<Map<String, dynamic>> Function() body, String? ifNoneMatch) {
    if (ifNoneMatch == db.etag) return LocalAnswer(304, null, db.etag);
    return LocalAnswer(200, body(), db.etag);
  }

  @visibleForTesting
  static LocalServer inMemory() =>
      LocalServer(LocalDataFile(MemoryBlobStore()));
}

/// Plugs the [LocalServer] into the Api's Dio client in place of the
/// network: every request is answered on the device (see Api.useLocalServer).
class LocalServerAdapter implements HttpClientAdapter {
  LocalServerAdapter([LocalServer? server]) : _server = server;

  final LocalServer? _server;

  LocalServer get server => _server ?? LocalServer.instance;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    // The repositories pass a path; the version check a whole URL.
    var path = options.path;
    if (path.startsWith('http')) path = Uri.parse(path).path;
    final query = path.indexOf('?');
    if (query >= 0) path = path.substring(0, query);

    Object? body = options.data;
    if (body is String && body.isNotEmpty) body = jsonDecode(body);

    String? ifNoneMatch;
    for (final MapEntry(:key, :value) in options.headers.entries) {
      if (key.toLowerCase() == 'if-none-match') ifNoneMatch = '$value';
    }

    final answer = await server.handle(options.method, path, body,
        ifNoneMatch: ifNoneMatch);
    final headers = <String, List<String>>{
      if (answer.etag != null) 'etag': [answer.etag!],
    };
    if (answer.body == null) {
      return ResponseBody.fromString('', answer.status, headers: headers);
    }
    return ResponseBody.fromString(jsonEncode(answer.body), answer.status,
        headers: {
          ...headers,
          Headers.contentTypeHeader: [Headers.jsonContentType],
        });
  }

  @override
  void close({bool force = false}) {}
}
