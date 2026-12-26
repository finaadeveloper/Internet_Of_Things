import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

// ====================== DEFAULT (bisa diubah dari tab Setelan) ======================
const String kNama = 'Ikfina Arzaqi';
const String kNimDefault = '3.34.25.3.10';
const String kBrokerDefault = '10.232.152.25';
const String kUserDefault = 'uas25_ikfina';
const String kPassDefault = 'uas25_ikfina';
const int kMaxPoints = 60;
const Color kSeed = Color(0xFFFF7A00);

void main() => runApp(const MyApp());

// ====================== APP + TEMA ======================
class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _mode = ThemeMode.light;

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: kSeed, brightness: b),
      scaffoldBackgroundColor:
          dark ? const Color(0xFF0E1014) : const Color(0xFFF4F5F9),
      appBarTheme: AppBarTheme(
        backgroundColor:
            dark ? const Color(0xFF0E1014) : const Color(0xFFF4F5F9),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'UAS IoT Dashboard',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _mode,
      home: HomeShell(
        isDark: _mode == ThemeMode.dark,
        onToggleTheme: () => setState(() {
          _mode = _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
        }),
      ),
    );
  }
}

// ====================== MODEL ======================
class Point {
  final DateTime t;
  final double v;
  Point(this.t, this.v);
}

class LogEntry {
  final DateTime t;
  final String dir; // PUB / SUB
  final String topic;
  final String payload;
  LogEntry(this.t, this.dir, this.topic, this.payload);
}

String _hms(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

// ====================== HALAMAN UTAMA ======================
class HomeShell extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;
  const HomeShell({super.key, required this.isDark, required this.onToggleTheme});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  // koneksi
  MqttServerClient? client;
  StreamSubscription? sub;
  bool connected = false;
  bool connecting = false;
  String connInfo = 'Belum terhubung';

  final hostC = TextEditingController(text: kBrokerDefault);
  final portC = TextEditingController(text: '1883');
  final userC = TextEditingController(text: kUserDefault);
  final passC = TextEditingController(text: kPassDefault);

  // topik
  String nim = kNimDefault;
  String topicSuhu = 'UAS25-IOT/$kNimDefault/SUHU';
  String topicHumi = 'UAS25-IOT/$kNimDefault/KELEMBAPAN';
  String topicLumen = 'UAS25-IOT/$kNimDefault/LUMEN';
  String topicStatus = 'UAS25-IOT/Status';

  final nimC = TextEditingController(text: kNimDefault);
  final tSuhuC = TextEditingController(text: 'UAS25-IOT/$kNimDefault/SUHU');
  final tHumiC =
      TextEditingController(text: 'UAS25-IOT/$kNimDefault/KELEMBAPAN');
  final tLumenC = TextEditingController(text: 'UAS25-IOT/$kNimDefault/LUMEN');
  final tStatusC = TextEditingController(text: 'UAS25-IOT/Status');

  // data
  double? suhu, humi, lumen;
  DateTime? tSuhu, tHumi, tLumen;
  final List<Point> hSuhu = [];
  final List<Point> hHumi = [];
  final List<Point> hLumen = [];
  bool running = false;
  final List<LogEntry> logs = [];

  // ---------------- MQTT ----------------
  Future<void> connect() async {
    if (connecting || connected) return;
    setState(() {
      connecting = true;
      connInfo = 'Menghubungkan...';
    });

    final id = 'uas25_ikfina_${DateTime.now().millisecondsSinceEpoch}';
    final c = MqttServerClient.withPort(
        hostC.text.trim(), id, int.tryParse(portC.text.trim()) ?? 1883);
    c.keepAlivePeriod = 30;
    c.setProtocolV311();
    c.logging(on: false);
    c.onDisconnected = _onDisconnected;
    c.connectionMessage = MqttConnectMessage()
        .withClientIdentifier(id)
        .authenticateAs(userC.text.trim(), passC.text.trim())
        .startClean();
    client = c;

    try {
      await c.connect();
    } catch (e) {
      c.disconnect();
      if (!mounted) return;
      setState(() {
        connecting = false;
        connected = false;
        connInfo = 'Gagal: $e';
      });
      return;
    }
    if (!mounted) return;

    if (c.connectionStatus?.state == MqttConnectionState.connected) {
      sub?.cancel();
      sub = c.updates!.listen(_onMessages);
      setState(() {
        connecting = false;
        connected = true;
        connInfo = 'Terhubung ke ${hostC.text.trim()}';
      });
      _subscribeAll();
    } else {
      final rc = c.connectionStatus?.returnCode;
      c.disconnect();
      setState(() {
        connecting = false;
        connected = false;
        connInfo = 'Gagal: $rc';
      });
    }
  }

  void _onDisconnected() {
    if (!mounted) return;
    setState(() {
      if (connected) connInfo = 'Terputus dari broker';
      connected = false;
      connecting = false;
    });
  }

  void disconnect() {
    client?.disconnect();
  }

  void _subscribeAll() {
    final c = client;
    if (c == null) return;
    for (final t in [topicSuhu, topicHumi, topicLumen, topicStatus]) {
      c.subscribe(t, MqttQos.atLeastOnce);
    }
    setState(() {
      _log('SUB', '(subscribe)',
          '$topicSuhu, $topicHumi, $topicLumen, $topicStatus');
    });
  }

  void _applyTopics() {
    final nw = [
      tSuhuC.text.trim(),
      tHumiC.text.trim(),
      tLumenC.text.trim(),
      tStatusC.text.trim(),
    ];
    if (nw.any((e) => e.isEmpty)) {
      _snack('Topik tidak boleh kosong');
      return;
    }
    final c = client;
    if (connected && c != null) {
      for (final t in [topicSuhu, topicHumi, topicLumen, topicStatus]) {
        c.unsubscribe(t);
      }
    }
    setState(() {
      topicSuhu = nw[0];
      topicHumi = nw[1];
      topicLumen = nw[2];
      topicStatus = nw[3];
      nim = nimC.text.trim();
    });
    if (connected && c != null) _subscribeAll();
    _snack('Topik diterapkan');
  }

  void _onMessages(List<MqttReceivedMessage<MqttMessage?>> msgs) {
    for (final m in msgs) {
      final p = m.payload as MqttPublishMessage;
      final text =
          MqttPublishPayload.bytesToStringAsString(p.payload.message).trim();
      _handle(m.topic, text);
    }
  }

  void _handle(String topic, String text) {
    final now = DateTime.now();
    setState(() {
      _log('SUB', topic, text);
      if (topic == topicSuhu) {
        final v = double.tryParse(text);
        if (v != null) {
          suhu = v;
          tSuhu = now;
          _push(hSuhu, now, v);
        }
      } else if (topic == topicHumi) {
        final v = double.tryParse(text);
        if (v != null) {
          humi = v;
          tHumi = now;
          _push(hHumi, now, v);
        }
      } else if (topic == topicLumen) {
        final v = double.tryParse(text);
        if (v != null) {
          lumen = v;
          tLumen = now;
          _push(hLumen, now, v);
        }
      } else if (topic == topicStatus) {
        final u = text.toUpperCase();
        if (u == 'START') running = true;
        if (u == 'STOP') running = false;
      }
    });
  }

  void _push(List<Point> list, DateTime t, double v) {
    list.add(Point(t, v));
    if (list.length > kMaxPoints) list.removeAt(0);
  }

  void _log(String dir, String topic, String payload) {
    logs.insert(0, LogEntry(DateTime.now(), dir, topic, payload));
    if (logs.length > 150) logs.removeLast();
  }

  void _sendControl(String cmd) {
    final c = client;
    if (!connected || c == null) {
      _snack('Belum terhubung ke broker');
      return;
    }
    final b = MqttClientPayloadBuilder()..addString(cmd);
    c.publishMessage(topicStatus, MqttQos.atLeastOnce, b.payload!);
    setState(() => _log('PUB', topicStatus, cmd));
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    sub?.cancel();
    client?.disconnect();
    for (final c in [
      hostC, portC, userC, passC, nimC, tSuhuC, tHumiC, tLumenC, tStatusC
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------- UI HELPER ----------------
  BoxDecoration _box() {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    return BoxDecoration(
      color: dark ? const Color(0xFF1A1D24) : Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      boxShadow: dark
          ? []
          : [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              )
            ],
    );
  }

  Widget _section(String text) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Text(text,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      );

  Widget _field(TextEditingController c, String label, IconData icon,
      {bool obscure = false,
      TextInputType? type,
      ValueChanged<String>? onChanged}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  // ---------------- BUILD ----------------
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pages = [_monitorPage(), _chartPage(), _logPage(), _settingsPage()];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Monitor & Kontrol IoT',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text('$kNama - $nim',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ],
        ),
        actions: [
          _connChip(),
          IconButton(
            tooltip: widget.isDark ? 'Mode terang' : 'Mode gelap',
            icon: Icon(widget.isDark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded),
            onPressed: widget.onToggleTheme,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.sensors_rounded), label: 'Monitor'),
          NavigationDestination(
              icon: Icon(Icons.show_chart_rounded), label: 'Grafik'),
          NavigationDestination(
              icon: Icon(Icons.terminal_rounded), label: 'Log'),
          NavigationDestination(
              icon: Icon(Icons.settings_rounded), label: 'Setelan'),
        ],
      ),
    );
  }

  Widget _connChip() {
    final color = connected
        ? Colors.green
        : (connecting ? Colors.orange : Colors.redAccent);
    final text =
        connected ? 'Online' : (connecting ? 'Connecting' : 'Offline');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.circle, size: 9, color: color),
        const SizedBox(width: 6),
        Text(text,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: color)),
      ]),
    );
  }

  // ---------------- TAB 1: MONITOR ----------------
  Widget _monitorPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _banner(),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: _metric(
              icon: Icons.thermostat_rounded,
              label: 'Suhu',
              value: suhu,
              unit: '°C',
              color: Colors.redAccent,
              topic: topicSuhu,
              time: tSuhu,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _metric(
              icon: Icons.water_drop_rounded,
              label: 'Kelembapan',
              value: humi,
              unit: '%',
              color: Colors.blue,
              topic: topicHumi,
              time: tHumi,
            ),
          ),
        ]),
        const SizedBox(height: 12),
        _lumenCard(),
        const SizedBox(height: 12),
        _controlCard(),
      ],
    );
  }

  Widget _banner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: connected
              ? [const Color(0xFFFF9A3D), const Color(0xFFFF6A00)]
              : [Colors.blueGrey.shade400, Colors.blueGrey.shade700],
        ),
      ),
      child: Row(children: [
        Icon(connected ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
            color: Colors.white, size: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(connInfo,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
              const SizedBox(height: 2),
              Text(
                connected
                    ? (running
                        ? 'Perangkat mengirim data (START)'
                        : 'Pengiriman data berhenti (STOP)')
                    : '${hostC.text.trim()}:${portC.text.trim()}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        if (!connected)
          FilledButton.tonal(
            onPressed: connecting ? null : connect,
            child: Text(connecting ? '...' : 'Connect'),
          ),
      ]),
    );
  }

  Widget _metric({
    required IconData icon,
    required String label,
    required double? value,
    required String unit,
    required Color color,
    required String topic,
    required DateTime? time,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 8),
            Expanded(
                child: Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value == null ? '--' : value.toStringAsFixed(1),
                  style: TextStyle(
                      fontSize: 34, fontWeight: FontWeight.w800, color: color)),
              const SizedBox(width: 4),
              Text(unit,
                  style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 10),
          Text(topic,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 10,
                  fontFamily: 'monospace',
                  color: cs.onSurfaceVariant)),
          Text(time == null ? 'Belum ada data' : 'Update ${_hms(time)}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  String _lumenLabel(double v) {
    if (v < 200) return 'Gelap';
    if (v < 500) return 'Redup';
    if (v < 800) return 'Cerah';
    return 'Terang';
  }

  Widget _lumenCard() {
    final cs = Theme.of(context).colorScheme;
    final v = lumen;
    final frac = v == null ? 0.0 : (v / 1023).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.wb_sunny_rounded,
                  color: Colors.amber, size: 22),
            ),
            const SizedBox(width: 8),
            const Expanded(
                child: Text('Cahaya (Lux)',
                    style: TextStyle(fontWeight: FontWeight.w600))),
            if (v != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(_lumenLabel(v),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 12)),
              ),
          ]),
          const SizedBox(height: 12),
          Text(v == null ? '--' : v.toStringAsFixed(0),
              style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: Colors.amber)),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: frac,
            minHeight: 10,
            borderRadius: BorderRadius.circular(8),
            color: Colors.amber,
            backgroundColor: Colors.amber.withOpacity(0.18),
          ),
          const SizedBox(height: 10),
          Text(topicLumen,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 10,
                  fontFamily: 'monospace',
                  color: cs.onSurfaceVariant)),
          Text(
              tLumen == null ? 'Belum ada data' : 'Update ${_hms(tLumen!)}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _controlCard() {
    final cs = Theme.of(context).colorScheme;
    final on = running;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box().copyWith(
        border: Border.all(
            color: on ? Colors.orange : cs.outlineVariant.withOpacity(0.5),
            width: on ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (on ? Colors.orange : Colors.grey).withOpacity(0.18),
              ),
              child: Icon(on ? Icons.power_rounded : Icons.power_off_rounded,
                  color: on ? Colors.orange : Colors.grey, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Kontrol Pengiriman Data',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text('Status : ${on ? "On" : "Off"}',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: on ? Colors.orange : cs.onSurfaceVariant)),
                  Text(topicStatus,
                      style: TextStyle(
                          fontSize: 10,
                          fontFamily: 'monospace',
                          color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: connected ? () => _sendControl('START') : null,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('START'),
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: connected ? () => _sendControl('STOP') : null,
                icon: const Icon(Icons.stop_rounded),
                label: const Text('STOP'),
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  // ---------------- TAB 2: GRAFIK ----------------
  Widget _chartPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _chartCard('Suhu', '°C', Colors.redAccent, hSuhu, 1),
        const SizedBox(height: 12),
        _chartCard('Kelembapan', '%', Colors.blue, hHumi, 1),
        const SizedBox(height: 12),
        _chartCard('Cahaya (Lux)', '', Colors.amber.shade700, hLumen, 0),
      ],
    );
  }

  Widget _chartCard(String title, String unit, Color color,
      List<Point> data, int decimals) {
    final cs = Theme.of(context).colorScheme;
    final last = data.isEmpty ? null : data.last.v;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15))),
            Text(
              last == null ? '--' : '${last.toStringAsFixed(decimals)} $unit',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 18, color: color),
            ),
          ]),
          Text('${data.length} titik data (maks $kMaxPoints)',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          const SizedBox(height: 10),
          SizedBox(
            height: 170,
            child: data.length < 2
                ? Center(
                    child: Text('Menunggu data dari perangkat...',
                        style: TextStyle(color: cs.onSurfaceVariant)))
                : CustomPaint(
                    size: Size.infinite,
                    painter: _LinePainter(
                      data.map((e) => e.v).toList(),
                      color,
                      cs.outlineVariant.withOpacity(0.5),
                      cs.onSurfaceVariant,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ---------------- TAB 3: LOG ----------------
  Widget _logPage() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(children: [
            Expanded(
                child: Text('${logs.length} pesan',
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            TextButton.icon(
              onPressed: logs.isEmpty ? null : () => setState(logs.clear),
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Hapus'),
            ),
          ]),
        ),
        Expanded(
          child: logs.isEmpty
              ? Center(
                  child: Text('Belum ada aktivitas Pub/Sub',
                      style: TextStyle(color: cs.onSurfaceVariant)))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: logs.length,
                  itemBuilder: (_, i) {
                    final e = logs[i];
                    final pub = e.dir == 'PUB';
                    final c = pub ? Colors.orange : Colors.teal;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: _box(),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: c.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(e.dir,
                                style: TextStyle(
                                    color: c,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.topic,
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontFamily: 'monospace',
                                        color: cs.onSurfaceVariant)),
                                const SizedBox(height: 2),
                                Text(e.payload,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          Text(_hms(e.t),
                              style: const TextStyle(fontSize: 11)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ---------------- TAB 4: SETELAN ----------------
  Widget _settingsPage() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _box(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _section('Koneksi Broker MQTT'),
              _field(hostC, 'IP Broker', Icons.dns_rounded,
                  onChanged: (_) => setState(() {})),
              _field(portC, 'Port', Icons.numbers_rounded,
                  type: TextInputType.number),
              _field(userC, 'Username', Icons.person_rounded),
              _field(passC, 'Password', Icons.lock_rounded, obscure: true),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: (connected || connecting) ? null : connect,
                    icon: const Icon(Icons.link_rounded),
                    label: const Text('Connect'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: connected ? disconnect : null,
                    icon: const Icon(Icons.link_off_rounded),
                    label: const Text('Disconnect'),
                  ),
                ),
              ]),
              const SizedBox(height: 4),
              const Text('Perubahan IP/user/password berlaku saat Connect berikutnya.',
                  style: TextStyle(fontSize: 11)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _box(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _section('Topik MQTT (bisa diedit)'),
              _field(nimC, 'NIM (isi otomatis ke 3 topik sensor)',
                  Icons.badge_rounded, onChanged: (v) {
                final n = v.trim();
                tSuhuC.text = 'UAS25-IOT/$n/SUHU';
                tHumiC.text = 'UAS25-IOT/$n/KELEMBAPAN';
                tLumenC.text = 'UAS25-IOT/$n/LUMEN';
              }),
              _field(tSuhuC, 'Topik Suhu', Icons.thermostat_rounded),
              _field(tHumiC, 'Topik Kelembapan', Icons.water_drop_rounded),
              _field(tLumenC, 'Topik Lumen', Icons.wb_sunny_rounded),
              _field(tStatusC, 'Topik Kontrol (START/STOP)',
                  Icons.toggle_on_rounded),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _applyTopics,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Terapkan Topik'),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                  'Kalau sedang terhubung, subscribe otomatis diperbarui. Nilai kembali ke default saat aplikasi ditutup.',
                  style: TextStyle(fontSize: 11)),
            ],
          ),
        ),
      ],
    );
  }
}

// ====================== PAINTER GRAFIK GARIS ======================
class _LinePainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final Color grid;
  final Color label;
  _LinePainter(this.values, this.color, this.grid, this.label);

  @override
  void paint(Canvas canvas, Size size) {
    const double left = 38, right = 10, top = 10, bottom = 10;
    final w = size.width - left - right;
    final h = size.height - top - bottom;

    double minV = values.reduce(math.min);
    double maxV = values.reduce(math.max);
    if (maxV - minV < 1) {
      minV -= 1;
      maxV += 1;
    } else {
      final pad = (maxV - minV) * 0.15;
      minV -= pad;
      maxV += pad;
    }

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final y = top + h * i / 3;
      canvas.drawLine(Offset(left, y), Offset(left + w, y), gridPaint);
      final v = maxV - (maxV - minV) * i / 3;
      final tp = TextPainter(
        text: TextSpan(
            text: v.toStringAsFixed(0),
            style: TextStyle(color: label, fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(left - 6 - tp.width, y - tp.height / 2));
    }

    final n = values.length;
    Offset pt(int i) => Offset(
          left + (n == 1 ? w : w * i / (n - 1)),
          top + h * (1 - (values[i] - minV) / (maxV - minV)),
        );

    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (int i = 1; i < n; i++) {
      line.lineTo(pt(i).dx, pt(i).dy);
    }
    final fill = Path.from(line)
      ..lineTo(pt(n - 1).dx, top + h)
      ..lineTo(pt(0).dx, top + h)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withOpacity(0.30), color.withOpacity(0.0)],
        ).createShader(Rect.fromLTWH(left, top, w, h)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(pt(n - 1), 4.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}