import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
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
  bool fail = false;
  Future<void> put(int id, Data data) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (fail) throw TimeoutException('Simulated outage');
    await receipts.record(id).put(db, data);
  }
}

class LogCubit extends Cubit<List<Visit>> {
  final Database db;
  final Upload upload;
  final DateTime Function() now;
  LogCubit(this.db, this.upload, {this.now = DateTime.now}) : super([]);
  bool online = false;
  bool busy = false;
  bool error = false;
  int? sending;
  Timer? _timer;
  int _seconds = 2;
  bool _again = false;

  void refresh() {
    if (!isClosed) emit([...state]);
  }

  Future<void> load() async {
    final rows = await visits.find(
      db,
      finder: Finder(sortOrders: [SortOrder('time', false)]),
    );
    emit([for (final r in rows) Visit(r.key, r.value)]);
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
    emit([Visit(id, data), ...state]);
    unawaited(sync());
  }

  void network(bool connected) {
    online = connected;
    refresh();
    if (online) unawaited(sync());
  }

  // The visit itself is the outbox. Mark it sent only after acknowledgement.
  Future<void> sync() async {
    if (!online || isClosed) return;
    if (busy) {
      _again = true;
      return;
    }
    _timer?.cancel();
    busy = true;
    error = false;
    try {
      for (final v in state.where((v) => !v.sent)) {
        if (!online || isClosed) break;
        sending = v.id;
        refresh();
        try {
          await upload(v.id, v.data).timeout(const Duration(seconds: 10));
          await visits.record(v.id).update(db, {'sent': true});
          if (isClosed) return;
          emit([
            for (final item in state)
              if (item.id == v.id)
                Visit(v.id, {...v.data, 'sent': true})
              else
                item,
          ]);
        } catch (_) {
          error = true;
        }
      }
    } finally {
      busy = false;
      sending = null;
      refresh();
      if (!isClosed && online && _again) {
        _again = false;
        unawaited(sync());
      } else if (!isClosed && online && error) {
        _timer = Timer(Duration(seconds: _seconds), sync);
        _seconds = (_seconds * 2).clamp(2, 60);
      } else {
        _seconds = 2;
      }
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
