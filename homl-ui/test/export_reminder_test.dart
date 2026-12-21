import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homl/helpers/export_reminder.dart';
import 'package:homl/helpers/localizations.dart';
import 'package:homl/l10n/app_localizations.dart';
import 'package:homl/pages/account/view/export_reminder_dialog.dart';
import 'package:material_ui/material_ui.dart';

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
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel, null);
  });

  group('with a server: once', () {
    test('not before 50 events', () async {
      expect(await ExportReminder.isDue(49), isFalse);
      expect(await ExportReminder.isDue(50), isTrue);
    });

    test('a long-standing account gets it at its next event', () async {
      expect(await ExportReminder.isDue(812), isTrue);
    });

    test('never again once shown', () async {
      await ExportReminder.markDone(50);
      expect(await ExportReminder.isDue(51), isFalse);
      expect(await ExportReminder.isDue(500), isFalse);
    });

    test('an export made earlier counts: the user knows already', () async {
      await ExportReminder.markDone(12);
      expect(await ExportReminder.isDue(50), isFalse);
    });
  });

  group('data on this device only: every 50 events', () {
    test('first at 50, then 50 events after the last reminder', () async {
      expect(await ExportReminder.isDue(50, repeat: true), isTrue);
      await ExportReminder.markDone(50);
      expect(await ExportReminder.isDue(99, repeat: true), isFalse);
      expect(await ExportReminder.isDue(100, repeat: true), isTrue);
    });

    test('an export pushes the next reminder back', () async {
      await ExportReminder.markDone(50);
      // Exported at 80 events: the next reminder waits for 130.
      await ExportReminder.markDone(80);
      expect(await ExportReminder.isDue(100, repeat: true), isFalse);
      expect(await ExportReminder.isDue(130, repeat: true), isTrue);
    });
  });

  test('a storage failure keeps the reminder quiet', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storageChannel,
            (call) async => throw PlatformException(code: 'broken'));
    expect(await ExportReminder.isDue(50), isFalse);
    await ExportReminder.markDone(50);
  });

  testWidgets('the dialog says how many events, and Later declines',
      (tester) async {
    bool? accepted;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => accepted =
              await ExportReminderDialog.show(context, eventCount: 50),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('50 events already!'), findsOneWidget);
    expect(find.textContaining('password-protected file'), findsOneWidget);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(accepted, isFalse);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export now'));
    await tester.pumpAndSettle();
    expect(accepted, isTrue);
  });
}
