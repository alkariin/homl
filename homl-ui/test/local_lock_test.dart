import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homl/components/pin_dialog.dart';
import 'package:homl/data/local/local_lock.dart';
import 'package:homl/data/local/local_server.dart';
import 'package:homl/data/repositories/api.dart';
import 'package:homl/data/repositories/users.repository.dart';
import 'package:homl/data/store/blob_store.dart';
import 'package:homl/data/store/local_store.dart';
import 'package:homl/data/sync/outbox.dart';
import 'package:homl/helpers/language.dart';
import 'package:homl/helpers/local_mode.dart';
import 'package:homl/helpers/pin_verifier.dart';
import 'package:homl/helpers/server_reachability.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storageChannel =
      MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late Map<String, String> storage;
  late DateTime clock;

  /// The fingerprint entry: null when none was written.
  String? entry;
  var fingerprintWorks = true;

  setUpAll(() => PinVerifier.iterations = 1000);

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
    clock = DateTime.utc(2026, 12, 21, 12);
    LocalLock.now = () => clock;
    entry = null;
    fingerprintWorks = true;
    LocalLock.writeEntry = (secret) async => entry = secret;
    LocalLock.readEntry = () async {
      if (!fingerprintWorks) throw Exception('prompt cancelled');
      return entry;
    };
    LocalLock.removeEntry = () async => entry = null;
  });

  tearDown(() {
    LocalLock.now = DateTime.now;
    LocalMode.setForTesting(false);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  group('the PIN', () {
    setUp(() => LocalLock.setPin('1234'));

    test('is stored hashed, never as typed', () async {
      expect(await LocalLock.factor(), LocalLockFactor.pin);
      expect(storage['localPin'], isNot(contains('1234')));
      expect(await LocalLock.verifyPin('1234'), isA<LocalPinMatch>());
    });

    test('three wrong ones, then waits that double', () async {
      Future<LocalPinCheck> wrong() => LocalLock.verifyPin('0000');

      expect(await wrong(),
          isA<LocalPinMismatch>().having((c) => c.triesLeft, 'left', 2));
      expect(await wrong(),
          isA<LocalPinMismatch>().having((c) => c.triesLeft, 'left', 1));
      expect(
          await wrong(),
          isA<LocalPinWait>()
              .having((c) => c.wait, 'wait', LocalLock.firstWait));

      // During the wait, nothing is checked, not even the right PIN, and
      // nothing counts.
      clock = clock.add(const Duration(seconds: 10));
      expect(
          await LocalLock.verifyPin('1234'),
          isA<LocalPinWait>()
              .having((c) => c.wait, 'wait', const Duration(seconds: 20)));
      expect(storage['localPinFailures'], '3');

      clock = clock.add(const Duration(seconds: 21));
      expect(
          await wrong(),
          isA<LocalPinWait>()
              .having((c) => c.wait, 'wait', const Duration(seconds: 60)));
      clock = clock.add(const Duration(seconds: 61));
      expect(
          await wrong(),
          isA<LocalPinWait>()
              .having((c) => c.wait, 'wait', const Duration(seconds: 120)));

      // The right one, once the wait is over, starts the count again.
      clock = clock.add(const Duration(seconds: 121));
      expect(await LocalLock.verifyPin('1234'), isA<LocalPinMatch>());
      expect(await wrong(),
          isA<LocalPinMismatch>().having((c) => c.triesLeft, 'left', 2));
    });

    test('never waits longer than an hour', () {
      expect(LocalLock.waitAfter(2), Duration.zero);
      expect(LocalLock.waitAfter(3), const Duration(seconds: 30));
      expect(LocalLock.waitAfter(9), const Duration(minutes: 32));
      expect(LocalLock.waitAfter(10), LocalLock.maxWait);
      expect(LocalLock.waitAfter(1000), LocalLock.maxWait);
    });

    test('a clock set back does not stretch the wait', () async {
      for (var i = 0; i < 3; i++) {
        await LocalLock.verifyPin('0000');
      }
      clock = clock.subtract(const Duration(days: 30));
      expect(await LocalLock.waitLeft(), LocalLock.maxWait);
    });

    test('turning it off, or the fingerprint on, forgets it', () async {
      await LocalLock.verifyPin('0000');
      await LocalLock.enableFingerprint();
      expect(await LocalLock.factor(), LocalLockFactor.fingerprint);
      expect(storage, isNot(contains('localPin')));
      expect(storage, isNot(contains('localPinFailures')));

      await LocalLock.disable();
      expect(await LocalLock.factor(), LocalLockFactor.none);
      expect(entry, isNull);
      expect(storage.keys.where((key) => key.startsWith('local')), isEmpty);
    });
  });

  group('the fingerprint', () {
    test('opens only when the prompt releases the entry', () async {
      await LocalLock.enableFingerprint();
      expect(entry, isNotEmpty);
      expect(await LocalLock.unlockWithFingerprint(), isTrue);

      fingerprintWorks = false;
      expect(await LocalLock.unlockWithFingerprint(), isFalse);
    });

    test('a PIN in its place removes its entry', () async {
      await LocalLock.enableFingerprint();
      await LocalLock.setPin('1234');
      expect(entry, isNull);
      expect(await LocalLock.factor(), LocalLockFactor.pin);
    });
  });

  group('the app without a server', () {
    late Api api;
    late UsersRepository users;
    late List<AuthenticationStatus> statuses;

    setUp(() async {
      ServerReachability.instance.reset();
      LocalStore.instance = LocalStore.inMemory();
      Outbox.resetForTesting();
      LocalServer.instance = LocalServer(LocalDataFile(MemoryBlobStore()));
      api = Api.internal(
          baseUrlOverride: 'https://api.test', initFromStorage: false);
      users = UsersRepository(api: api);
      statuses = [];
      api.status.skip(1).listen(statuses.add);
    });

    tearDown(() => api.dispose());

    test('opens straight in without a lock', () async {
      await users.useWithoutServer(Language.en);
      await Future<void>.delayed(Duration.zero);
      expect(statuses, [AuthenticationStatus.authenticated]);
    });

    test('asks for the PIN, from the sign-in screen too', () async {
      await LocalLock.setPin('1234');

      await users.useWithoutServer(Language.en);
      await Future<void>.delayed(Duration.zero);
      expect(statuses, [AuthenticationStatus.pinCheck]);

      final wrong = await api.sendPinAuth('0000');
      expect(wrong.success, isFalse);
      expect(wrong.attemptsRemaining, 2);
      // Nothing went to the network for it.
      expect(api.api.httpClientAdapter, isA<LocalServerAdapter>());

      final right = await api.sendPinAuth('1234');
      await Future<void>.delayed(Duration.zero);
      expect(right.success, isTrue);
      expect(statuses.last, AuthenticationStatus.authenticated);
    });

    test('says how long to wait', () async {
      await LocalLock.setPin('1234');
      LocalMode.setForTesting(true);
      await api.openLocal();
      await api.sendPinAuth('0000');
      await api.sendPinAuth('0000');

      final third = await api.sendPinAuth('0000');
      expect(third.success, isFalse);
      expect(third.locked, isFalse);
      expect(third.retryAfter, LocalLock.firstWait);
      expect(statuses, isNot(contains(AuthenticationStatus.pinLocked)));
    });

    test('the fingerprint opens, or offers to try again', () async {
      await LocalLock.enableFingerprint();
      LocalMode.setForTesting(true);

      await api.openLocal();
      await Future<void>.delayed(Duration.zero);
      expect(statuses, [AuthenticationStatus.authenticated]);

      fingerprintWorks = false;
      expect(await api.retryBiometricAuth(), isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(statuses.last, AuthenticationStatus.biometricCheck);
    });

    test('erasing the data takes the lock with it', () async {
      await users.useWithoutServer(Language.en);
      await LocalLock.setPin('1234');

      await users.eraseLocalData();

      expect(await LocalLock.factor(), LocalLockFactor.none);
      expect(storage, isNot(contains('localPin')));
    });
  });

  group('the PIN dialog', () {
    Future<void> open(
        WidgetTester tester, Future<PinAuthResult> Function(String) onChanged,
        {VoidCallback? forgotPin}) async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
            body: PinDialog(onChanged: onChanged, forgotPin: forgotPin)),
      ));
      await tester.pump();
    }

    testWidgets('counts the wait down, then takes a PIN again', (tester) async {
      var calls = 0;
      await open(tester, (_) async {
        calls++;
        return const PinAuthResult(
            success: false, retryAfter: Duration(seconds: 2));
      });

      await tester.enterText(find.byType(EditableText), '0000');
      await tester.pump();
      expect(calls, 1);
      expect(find.text('Too many tries: wait 0:02'), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('wait 0:01'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.textContaining('Too many tries'), findsNothing);
    });

    testWidgets('offers the way out when there is no login', (tester) async {
      var forgot = 0;
      await open(tester, (_) async => const PinAuthResult(success: false),
          forgotPin: () => forgot++);

      expect(find.text('Return to login'), findsNothing);
      await tester.tap(find.byKey(const Key('pin_forgot')));
      expect(forgot, 1);
    });
  });
}
