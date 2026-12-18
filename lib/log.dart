import 'dart:async';
import 'package:get/get.dart';
import 'package:sembast/sembast.dart';

typedef Data = Map<String, Object?>;
typedef Upload = Future<void> Function(int id, Data data);
final visits = intMapStoreFactory.store('visits');
final receipts = intMapStoreFactory.store('mock_server');

class Visit {
  final int id;
  final Data data;
  Visit(this.id, this.data);
  String get shop => data['shop'] as String;
  String get outcome => data['outcome'] as String;
  String get note => data['note'] as String;
  DateTime get time => DateTime.fromMillisecondsSinceEpoch(data['time'] as int);
  bool get sent => data['sent'] == true;
  bool on(DateTime date) =>
      time.year == date.year &&
      time.month == date.month &&
      time.day == date.day;
}

// A second collection simulates a server accepting an idempotent PUT.
class LocalServer {
  final Database db;
  LocalServer(this.db);
  final fail = false.obs;
  Future<void> put(int id, Data data) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (fail.value) throw TimeoutException('Simulated outage');
    await receipts.record(id).put(db, data);
  }
}

class VisitController extends GetxController {
  final Database db;
  final Upload upload;
  final DateTime Function() now;
  VisitController(this.db, this.upload, {this.now = DateTime.now});
  final entries = <Visit>[].obs;
  final online = false.obs;
  final busy = false.obs;
  bool error = false;
  final sending = RxnInt();
  Timer? _timer;
  int _seconds = 2;
  bool _again = false;

  Future<void> load() async {
    final rows = await visits.find(
      db,
      finder: Finder(sortOrders: [SortOrder('time', false)]),
    );
    entries.assignAll([for (final r in rows) Visit(r.key, r.value)]);
  }

  Future<void> add(String shop, String outcome, String note) async {
    if (shop.trim().isEmpty) throw ArgumentError('Missing shop');
    final data = <String, Object?>{
      'shop': shop.trim(),
      'outcome': outcome,
      'note': note.trim(),
      'time': now().millisecondsSinceEpoch,
      'sent': false,
    };
    final id = await visits.add(db, data);
    if (isClosed) return;
    entries.insert(0, Visit(id, data));
    unawaited(sync());
  }

  void network(bool connected) {
    online.value = connected;

    if (online.value) unawaited(sync());
  }

  // The visit itself is the outbox. Mark it sent only after acknowledgement.
  Future<void> sync() async {
    if (!online.value || isClosed) return;
    if (busy.value) {
      _again = true;
      return;
    }
    _timer?.cancel();
    busy.value = true;
    error = false;
    try {
      for (final v in entries.where((v) => !v.sent).toList()) {
        if (!online.value || isClosed) break;
        sending.value = v.id;

        try {
          await upload(v.id, v.data).timeout(const Duration(seconds: 10));
          await visits.record(v.id).update(db, {'sent': true});
          if (isClosed) return;
          final index = entries.indexWhere((item) => item.id == v.id);
          if (index >= 0) {
            entries[index] = Visit(v.id, {...v.data, 'sent': true});
          }
        } catch (_) {
          error = true;
        }
      }
    } finally {
      busy.value = false;
      sending.value = null;

      if (!isClosed && online.value && _again) {
        _again = false;
        unawaited(sync());
      } else if (!isClosed && online.value && error) {
        _timer = Timer(Duration(seconds: _seconds), sync);
        _seconds = (_seconds * 2).clamp(2, 60);
      } else {
        _seconds = 2;
      }
    }
  }

  @override
  void onClose() {
    _timer?.cancel();
    entries.close();
    online.close();
    busy.close();
    sending.close();
    super.onClose();
  }
}
