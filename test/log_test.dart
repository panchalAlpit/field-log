import 'dart:async';
import 'dart:io';
import 'package:field_log/log.dart';
import 'package:field_log/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test(
    'offline visits survive closing and reopening the database across midnight',
    () async {
      final dir = await Directory.systemTemp.createTemp('field_test');
      final path = '${dir.path}/visits.db';
      var db = await databaseFactoryIo.openDatabase(path);
      final first = LogCubit(
        db,
        (_, _) async => fail('offline upload'),
        now: () => DateTime(2026, 3, 1, 23, 59),
      );
      await first.add('  Market  ', 'Closed', 'Return tomorrow');
      await first.close();
      await db.close();
      db = await databaseFactoryIo.openDatabase(path);
      final second = LogCubit(db, (id, data) async {
        await receipts.record(id).put(db, data);
      });
      await second.load();
      final saved = second.state.single;
      expect(saved.shop, 'Market');
      expect(saved.note, 'Return tomorrow');
      expect(saved.sent, isFalse);
      expect(saved.on(DateTime(2026, 3, 2)), isFalse);
      final done = second.stream.firstWhere((rows) => rows.single.sent);
      second.network(true);
      await done;
      expect(await receipts.count(db), 1);
      await second.close();
      await db.close();
      await dir.delete(recursive: true);
    },
  );

  test('late acknowledgement retries without duplicating a visit', () async {
    final db = await databaseFactoryMemory.openDatabase('retry');
    int calls = 0;
    final log = LogCubit(db, (id, data) async {
      await receipts.record(id).put(db, data);
      if (++calls == 1) throw TimeoutException('lost ack');
    });
    await log.add('Kiran', 'Follow up', '');
    log.online = true;
    await log.sync();
    expect(log.state.single.sent, isFalse);
    expect(log.error, isTrue);
    await log.sync();
    await log.sync();
    expect(calls, 2);
    expect(log.state.single.sent, isTrue);
    expect(await receipts.count(db), 1);
    await log.close();
    await db.close();
  });

  test('automatic retry drains a failed queue without a tap', () async {
    final db = await databaseFactoryMemory.openDatabase('auto');
    int calls = 0;
    final log = LogCubit(db, (id, data) async {
      if (++calls == 1) throw TimeoutException('outage');
    });
    await log.add('Market', 'Closed', '');
    final done = log.stream.firstWhere((rows) => rows.single.sent);
    log.network(true);
    await done.timeout(const Duration(seconds: 6));
    expect(calls, 2);
    await log.close();
    await db.close();
  });

  test(
    'concurrent sync requests and a new save do not lose or duplicate work',
    () async {
      final db = await databaseFactoryMemory.openDatabase('concurrent');
      final gate = Completer<void>();
      final ids = <int>[];
      final log = LogCubit(db, (id, data) async {
        ids.add(id);
        await gate.future;
      });
      await log.add('First', 'Closed', '');
      log.network(true);
      await log.sync();
      await log.add('Second', 'Closed', '');
      final done = log.stream.firstWhere(
        (rows) => rows.length == 2 && rows.every((v) => v.sent),
      );
      gate.complete();
      await done.timeout(const Duration(seconds: 3));
      expect(ids.length, 2);
      expect(ids.toSet().length, 2);
      await log.close();
      await db.close();
    },
  );

  testWidgets('form requires shop and outcome and saves offline', (
    tester,
  ) async {
    final db = await databaseFactoryMemory.openDatabase('form');
    final log = LogCubit(db, (_, _) async {});
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AddVisit(log)),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter the shop'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Cafe');
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(log.state.single.shop, 'Cafe');
    expect(log.state.single.sent, isFalse);
    expect(find.text('Open'), findsOneWidget);
    await log.close();
    await db.close();
  });
}
