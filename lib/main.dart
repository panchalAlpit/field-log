import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'storage.dart' if (dart.library.js_interop) 'storage_web.dart';
import 'log.dart';

const ink = Color(0xff102f32),
    teal = Color(0xff006b60),
    lime = Color(0xffd3f78b),
    paper = Color(0xfff4f6f2);
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final db = await openLog();
    final server = LocalServer(db);
    final log = LogCubit(db, server.put);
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
  final LogCubit log;
  final LocalServer server;
  const FieldLog(this.log, this.server, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Field Log',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: teal, primary: teal),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: lime,
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    ),
    home: Home(log, server),
  );
}

class Home extends StatefulWidget {
  final LogCubit log;
  final LocalServer server;
  const Home(this.log, this.server, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  LogCubit get log => widget.log;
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
    clock = Timer.periodic(const Duration(minutes: 1), (_) => log.refresh());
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
      log.refresh();
      check();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    watch?.cancel();
    clock?.cancel();
    log.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: BlocBuilder<LogCubit, List<Visit>>(
            bloc: log,
            builder: (context, all) {
              final now = log.now();
              final today = all.where((v) => v.on(now)).toList();
              final waiting = all.where((v) => !v.sent).length;
              final down = widget.server.fail;
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.explore_rounded,
                              color: teal,
                              size: 30,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Field Log',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                            const Spacer(),
                            PopupMenuButton<bool>(
                              tooltip: 'Sync simulator',
                              icon: const Icon(Icons.tune_rounded),
                              onSelected: (value) {
                                widget.server.fail = value;
                                log.refresh();
                                log.sync();
                              },
                              itemBuilder: (_) => [
                                CheckedPopupMenuItem(
                                  value: !down,
                                  checked: down,
                                  child: const Text('Simulate server outage'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: ink,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat(
                                  'EEEE, d MMMM',
                                ).format(now).toUpperCase(),
                                style: const TextStyle(
                                  color: lime,
                                  fontSize: 12,
                                  letterSpacing: 1.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "${today.length} ${today.length == 1 ? 'visit' : 'visits'} today",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Divider(height: 32, color: Colors.white24),
                              Row(
                                children: [
                                  Icon(
                                    !log.online
                                        ? Icons.cloud_off_outlined
                                        : waiting > 0
                                        ? Icons.cloud_upload_outlined
                                        : Icons.cloud_done_outlined,
                                    color: lime,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      !log.online
                                          ? 'Offline · $waiting pending'
                                          : down
                                          ? 'Simulated outage · $waiting pending'
                                          : waiting == 0
                                          ? 'All visits synced'
                                          : log.busy
                                          ? 'Syncing · $waiting pending'
                                          : '$waiting pending · Auto-retry on',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  if (waiting > 0 && log.online && !log.busy)
                                    TextButton(
                                      onPressed: log.sync,
                                      child: const Text(
                                        'Retry',
                                        style: TextStyle(color: lime),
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
                              widget.server.fail = false;
                              log.refresh();
                              log.sync();
                            },
                            icon: const Icon(Icons.wifi),
                            label: const Text('Restore simulated server'),
                          ),
                        const SizedBox(height: 26),
                        const Text(
                          "Today’s visits",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: ink,
                          ),
                        ),
                        if (today.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 52),
                            child: Column(
                              children: [
                                CircleAvatar(
                                  backgroundColor: Color(0xffdbece4),
                                  radius: 38,
                                  child: Icon(
                                    Icons.storefront_rounded,
                                    color: teal,
                                    size: 38,
                                  ),
                                ),
                                SizedBox(height: 18),
                                Text(
                                  'No visits yet',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                    color: ink,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Log your first stop, even without a signal.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        for (final v in today)
                          VisitTile(v, sending: log.sending == v.id),
                        if (waiting > today.where((v) => !v.sent).length) ...[
                          const SizedBox(height: 20),
                          const Text(
                            'Earlier visits awaiting sync',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          for (final v in all.where(
                            (v) => !v.sent && !v.on(now),
                          ))
                            VisitTile(
                              v,
                              sending: log.sending == v.id,
                              earlier: true,
                            ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: FilledButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AddVisit(log)),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Log visit'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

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
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  v.shop,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                DateFormat(earlier ? 'd MMM HH:mm' : 'HH:mm').format(v.time),
              ),
            ],
          ),
          if (v.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(v.note),
            ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              Text(
                v.outcome,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                v.sent
                    ? '✓ Synced'
                    : sending
                    ? 'Syncing…'
                    : 'Pending sync',
                style: TextStyle(
                  color: v.sent ? teal : const Color(0xff925100),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AddVisit extends StatefulWidget {
  final LogCubit log;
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
      appBar: AppBar(title: const Text('Log visit'), backgroundColor: paper),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextField(
                  controller: shop,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Shop name',
                    prefixIcon: Icon(Icons.storefront_outlined),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Outcome',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final label in [
                      'Order placed',
                      'Follow up',
                      'No order',
                      'Closed',
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: outcome == label,
                        onSelected: (_) => setState(() => outcome = label),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: note,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Saved on this device first. Sync retries automatically.',
                ),
                if (error != null)
                  Text(error!, style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: saving ? null : save,
                  child: Text(saving ? 'Saving…' : 'Save visit'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
