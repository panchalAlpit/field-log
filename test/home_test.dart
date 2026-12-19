import 'package:field_log/log.dart';
import 'package:field_log/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  testWidgets('GetX updates the visible queue from offline to synced', (
    tester,
  ) async {
    const events = MethodChannel(
      'dev.fluttercommunity.plus/connectivity_status',
    );
    const check = MethodChannel('dev.fluttercommunity.plus/connectivity');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(events, (_) async => null);
    messenger.setMockMethodCallHandler(check, (_) async => ['none']);
    final db = await databaseFactoryMemory.openDatabase('home');
    final server = LocalServer(db);
    final controller = Get.put(VisitController(db, server.put));
    await tester.pumpWidget(FieldLog(controller, server));
    await tester.pumpAndSettle();
    expect(find.text('No visits yet'), findsOneWidget);
    await tester.tap(find.text('Log visit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Garden Market');
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(find.text('Garden Market'), findsOneWidget);
    expect(find.text('Pending sync'), findsOneWidget);
    controller.network(true);
    await tester.pump();
    expect(find.text('Syncing…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(VisitTile),
        matching: find.text('Synced'),
      ),
      findsOneWidget,
    );
    expect(find.text('1/1'), findsOneWidget);
    final dates = find.descendant(
      of: find.byType(WeekStrip),
      matching: find.byType(InkWell),
    );
    expect(dates, findsNWidgets(7));
    await tester.tap(dates.at(5));
    await tester.pumpAndSettle();
    expect(find.text('No visits recorded'), findsOneWidget);
    expect(find.text('Garden Market'), findsNothing);
    await tester.tap(find.text('Log visit'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Garden Market'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(controller.isClosed, isTrue);
    messenger.setMockMethodCallHandler(events, null);
    messenger.setMockMethodCallHandler(check, null);
    await db.close();
  });
}
