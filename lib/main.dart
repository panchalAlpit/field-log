import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'storage.dart' if (dart.library.js_interop) 'storage_web.dart';
import 'log.dart';

import 'glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final db = await openLog();
    final server = LocalServer(db);
    final log = Get.put(VisitController(db, server.put));
    await log.load();
    runApp(FieldLog(log, server));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Cannot open local storage. Check device space and reopen Field Log.',
            ),
          ),
        ),
      ),
    );
  }
}

class FieldLog extends StatelessWidget {
  final VisitController log;
  final LocalServer server;
  const FieldLog(this.log, this.server, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Field Log',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: Brightness.light,
        primary: active,
        surface: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: caption.copyWith(fontSize: 15),
        contentPadding: const EdgeInsets.all(16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: active, width: 1.5),
        ),
      ),
    ),
    home: Home(log, server),
  );
}

class Home extends StatefulWidget {
  final VisitController log;
  final LocalServer server;
  const Home(this.log, this.server, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  DateTime? selectedDay;
  VisitController get log => widget.log;
  StreamSubscription<List<ConnectivityResult>>? watch;
  Timer? clock;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    watch = Connectivity().onConnectivityChanged.listen(
      connection,
      onError: (_) => log.network(true),
    );
    check();
    clock = Timer.periodic(
      const Duration(minutes: 1),
      (_) => log.entries.refresh(),
    );
  }

  void connection(List<ConnectivityResult> values) =>
      log.network(values.any((v) => v != ConnectivityResult.none));
  Future<void> check() async {
    try {
      final values = await Connectivity().checkConnectivity();
      if (mounted) connection(values);
    } catch (_) {
      if (mounted) log.network(true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      log.entries.refresh();

      check();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    watch?.cancel();
    clock?.cancel();
    Get.delete<VisitController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FieldBackground(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Row(
              children: [
                const Glass(
                  radius: 32,
                  padding: 10,
                  child: Icon(
                    Icons.explore_rounded,
                    color: Color(0xfff87806),
                    size: 26,
                  ),
                ),
                const Expanded(
                  child: Center(child: Text('Field Log', style: title)),
                ),
                Glass(
                  radius: 32,
                  padding: 0,
                  child: PopupMenuButton<bool>(
                    tooltip: 'Sync simulator',
                    icon: const Icon(Icons.tune_rounded),
                    onSelected: (v) {
                      widget.server.fail.value = v;
                      log.sync();
                    },
                    itemBuilder: (_) => [
                      CheckedPopupMenuItem(
                        value: !widget.server.fail.value,
                        checked: widget.server.fail.value,
                        child: const Text('Simulate server outage'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Obx(() {
              final all = log.entries.toList();
              final now = log.now();
              final date = selectedDay ?? now;
              final current = DateUtils.isSameDay(date, now);
              final today = all.where((v) => v.on(date)).toList();
              final earlier = all.where((v) => !v.sent && !v.on(date)).toList();
              final waiting = all.where((v) => !v.sent).length;
              final down = widget.server.fail.value,
                  online = log.online.value,
                  busy = log.busy.value;
              final sending = log.sending.value;
              final color = !online || down || waiting > 0 ? pending : success;
              final status = !online
                  ? 'Offline · $waiting pending'
                  : down
                  ? 'Simulated outage · $waiting pending'
                  : waiting == 0
                  ? 'All visits synced'
                  : busy
                  ? 'Syncing · $waiting pending'
                  : '$waiting pending · Auto-retry on';
              return ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  WeekStrip(
                    now: now,
                    selected: date,
                    select: (d) => setState(
                      () =>
                          selectedDay = DateUtils.isSameDay(d, now) ? null : d,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Glass(
                    hero: true,
                    padding: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    DateFormat('d MMMM yyyy').format(date),
                                    style: caption,
                                  ),
                                  Wrap(
                                    spacing: 7,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        '${today.length}',
                                        style: title.copyWith(
                                          fontSize: 40,
                                          fontWeight: FontWeight.w500,
                                          letterSpacing: -1.6,
                                        ),
                                      ),
                                      Text(
                                        today.length == 1 ? 'visit' : 'visits',
                                        style: caption.copyWith(fontSize: 17),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            SyncDial(
                              total: today.length,
                              sent: today.where((v) => v.sent).length,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final value in [
                              'Order placed',
                              'Follow up',
                              'Other',
                            ])
                              Expanded(
                                child: OutcomeCount(
                                  name: value,
                                  count: today
                                      .where(
                                        (v) => value == 'Other'
                                            ? ![
                                                'Order placed',
                                                'Follow up',
                                              ].contains(v.outcome)
                                            : v.outcome == value,
                                      )
                                      .length,
                                  total: today.length,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              !online
                                  ? Icons.cloud_off_rounded
                                  : waiting > 0 || down
                                  ? Icons.cloud_upload_outlined
                                  : Icons.cloud_done_outlined,
                              color: color,
                              size: 22,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                status,
                                style: label.copyWith(color: color),
                              ),
                            ),
                            if (waiting > 0 && online && !busy)
                              TextButton(
                                onPressed: log.sync,
                                child: const Text(
                                  'Retry',
                                  style: TextStyle(color: active),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (down)
                    TextButton.icon(
                      onPressed: () {
                        widget.server.fail.value = false;
                        log.sync();
                      },
                      icon: const Icon(Icons.wifi),
                      label: const Text('Restore simulated server'),
                    ),
                  const SizedBox(height: 24),
                  Text(
                    current
                        ? 'Today’s visits'
                        : DateFormat('EEEE, d MMM').format(date),
                    style: title,
                  ),
                  const SizedBox(height: 14),
                  if (today.isEmpty)
                    Glass(
                      padding: 26,
                      child: Column(
                        children: [
                          SizedBox(height: 10),
                          Glass(
                            radius: 24,
                            padding: 17,
                            child: Icon(
                              Icons.storefront_rounded,
                              color: active,
                              size: 36,
                            ),
                          ),
                          SizedBox(height: 18),
                          Text(
                            current ? 'No visits yet' : 'No visits recorded',
                            style: title,
                          ),
                          SizedBox(height: 8),
                          Text(
                            current
                                ? 'Log your first stop, even without a signal.'
                                : 'Select another date to view its visits.',
                            style: caption,
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 10),
                        ],
                      ),
                    ),
                  for (final v in today) VisitTile(v, sending: sending == v.id),
                  if (earlier.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Text('Other dates awaiting sync', style: label),
                    ),
                    for (final v in earlier)
                      VisitTile(v, sending: sending == v.id, earlier: true),
                  ],
                ],
              );
            }),
          ),
          ActionButton('Log visit', Icons.add_rounded, () {
            setState(() => selectedDay = null);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AddVisit(log)),
            );
          }),
        ],
      ),
    ),
  );
}

const outcomes = {
  'Order placed': Icons.shopping_bag_outlined,
  'Follow up': Icons.event_repeat_rounded,
  'No order': Icons.remove_shopping_cart_outlined,
  'Closed': Icons.lock_outline_rounded,
};

class VisitTile extends StatelessWidget {
  final Visit visit;
  final bool sending, earlier;
  const VisitTile(
    this.visit, {
    required this.sending,
    this.earlier = false,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final v = visit;
    final color = v.sent
        ? success
        : sending
        ? active
        : pending;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Glass(
        radius: 19,
        padding: 13,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.storefront_outlined, color: accent, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(v.shop, style: title.copyWith(fontSize: 18)),
                ),
                const SizedBox(width: 6),
                Text(
                  DateFormat(earlier ? 'd MMM HH:mm' : 'HH:mm').format(v.time),
                  style: caption,
                ),
              ],
            ),
            if (v.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(v.note, style: caption.copyWith(fontSize: 15)),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(outcomes[v.outcome], size: 17, color: muted),
                    const SizedBox(width: 6),
                    Flexible(child: Text(v.outcome, style: caption)),
                  ],
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          v.sent
                              ? Icons.check_rounded
                              : sending
                              ? Icons.sync_rounded
                              : Icons.schedule_rounded,
                          size: 15,
                          color: color,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            v.sent
                                ? 'Synced'
                                : sending
                                ? 'Syncing…'
                                : 'Pending sync',
                            style: label.copyWith(fontSize: 13, color: color),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AddVisit extends StatefulWidget {
  final VisitController log;
  const AddVisit(this.log, {super.key});
  @override
  State<AddVisit> createState() => _AddVisitState();
}

class _AddVisitState extends State<AddVisit> {
  final shop = TextEditingController(), note = TextEditingController();
  String? outcome;
  bool saving = false;
  String? error;
  @override
  void dispose() {
    shop.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving) return;
    if (shop.text.trim().isEmpty || outcome == null) {
      setState(() => error = 'Enter the shop name and choose an outcome.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.log.add(shop.text, outcome!, note.text);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error =
              'Could not save locally. Check available space and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      body: FieldBackground(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
              child: Row(
                children: [
                  Glass(
                    radius: 32,
                    padding: 0,
                    child: BackButton(
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(child: Text('Log visit', style: title)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  Glass(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Shop name', style: label),
                        const SizedBox(height: 10),
                        TextField(
                          controller: shop,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Enter shop name',
                            prefixIcon: Icon(
                              Icons.storefront_outlined,
                              color: active,
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text('Outcome', style: label),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final option in outcomes.entries)
                              ChoiceChip(
                                label: Text(option.key),
                                avatar: Icon(
                                  outcome == option.key
                                      ? Icons.check_rounded
                                      : option.value,
                                  size: 17,
                                  color: active,
                                ),
                                showCheckmark: false,
                                backgroundColor: Colors.white.withValues(
                                  alpha: .92,
                                ),
                                selectedColor: const Color(0xffffead6),
                                labelStyle: label.copyWith(
                                  fontSize: 14,
                                  color: ink,
                                ),
                                side: BorderSide(
                                  color: outcome == option.key
                                      ? accent
                                      : outline,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                                selected: outcome == option.key,
                                onSelected: (_) =>
                                    setState(() => outcome = option.key),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Text('Note (optional)', style: label),
                        const SizedBox(height: 10),
                        TextField(
                          controller: note,
                          maxLines: 3,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Add notes or next steps…',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          color: active,
                          size: 21,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Saved on this device first. Sync retries automatically.',
                            style: caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: const TextStyle(
                      color: pending,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ActionButton(
              saving ? 'Saving…' : 'Save visit',
              Icons.check_rounded,
              saving ? null : save,
            ),
          ],
        ),
      ),
    ),
  );
}

class WeekStrip extends StatelessWidget {
  final DateTime now, selected;
  final ValueChanged<DateTime> select;
  const WeekStrip({
    super.key,
    required this.now,
    required this.selected,
    required this.select,
  });
  @override
  Widget build(BuildContext context) => Row(
    children: List.generate(7, (index) {
      final day = DateTime(now.year, now.month, now.day - 6 + index);
      final chosen = DateUtils.isSameDay(day, selected);
      return Expanded(
        child: Semantics(
          button: true,
          selected: chosen,
          label: DateFormat.yMMMMEEEEd().format(day),
          child: InkWell(
            onTap: () => select(day),
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: chosen ? const Color(0xeaffffff) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    DateFormat('EE').format(day).substring(0, 2),
                    style: caption.copyWith(fontSize: 12),
                  ),
                  Text('${day.day}', style: label),
                  const SizedBox(height: 3),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: chosen ? accent : Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }),
  );
}

class OutcomeCount extends StatelessWidget {
  final String name;
  final int count, total;
  const OutcomeCount({
    super.key,
    required this.name,
    required this.count,
    required this.total,
  });
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 2),
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      color: const Color(0x8feeedea),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: label.copyWith(fontSize: 12)),
        Text('$count', style: caption.copyWith(color: ink)),
        const SizedBox(height: 5),
        LinearProgressIndicator(
          value: total == 0 ? 0 : count / total,
          minHeight: 5,
          borderRadius: BorderRadius.circular(6),
          backgroundColor: const Color(0xffdedbd8),
          color: name == 'Order placed'
              ? const Color(0xfffa8500)
              : name == 'Follow up'
              ? accent
              : const Color(0xffecb125),
        ),
      ],
    ),
  );
}
