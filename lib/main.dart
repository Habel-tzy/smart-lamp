// Smart Lamp ESP32 - Aplikasi Flutter (Firebase Realtime Database)
//
// Struktur data (/smart_lamp):
//   /smart_lamp/control -> ditulis aplikasi & tombol ESP32 :
//                          power, brightness, color, mode, on_hour, on_min, off_hour, off_min
//   /smart_lamp/status  -> ditulis ESP32 :
//                          lamp_on, brightness, color, mode, ldr, motion, time, last_seen
//
// Dependensi (pubspec.yaml): firebase_core, firebase_database
// File lib/firebase_options.dart dibuat oleh: flutterfire configure --project=smart-lamp-iot-berbasis-esp32

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';

// Fallback URL jika databaseURL belum terisi otomatis di firebase_options.dart.
// Pastikan sesuai persis dengan URL di Firebase Console -> Realtime Database.
const String kFallbackDatabaseUrl =
    'https://smart-lamp-iot-berbasis-esp32-default-rtdb.asia-southeast1.firebasedatabase.app';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  try {
    await FirebaseAuth.instance.signInAnonymously();
  } catch (_) {
    // Error akses database akan ditampilkan di layar utama.
  }
  runApp(const SmartLampApp());
}

class SmartLampApp extends StatelessWidget {
  const SmartLampApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Smart Lamp ESP32',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.amber, useMaterial3: true),
        home: const LampPage(),
      );
}

class LampPage extends StatefulWidget {
  const LampPage({super.key});

  @override
  State<LampPage> createState() => _LampPageState();
}

class _LampPageState extends State<LampPage> {
  // Pilihan warna (heksadesimal RRGGBB tanpa '#') yang dikirim ke ESP32.
  static const _palette = <String>[
    'FFFFFF', // putih
    'FFD27D', // warm white
    'FF0000', // merah
    '00FF00', // hijau
    '0000FF', // biru
    'FF8800', // oranye
    '9C27B0', // ungu
  ];

  late final FirebaseDatabase _db;
  late final DatabaseReference _controlRef;
  late final DatabaseReference _statusRef;

  StreamSubscription<DatabaseEvent>? _controlSub;
  StreamSubscription<DatabaseEvent>? _statusSub;
  StreamSubscription<DatabaseEvent>? _offsetSub;
  Timer? _tick;

  // Data kontrol (/smart_lamp/control)
  bool _power = false;
  double _brightness = 100;
  String _mode = 'manual';
  String _colorHex = 'FFFFFF';
  int _onHour = 18;
  int _onMin = 0;
  int _offHour = 23;
  int _offMin = 0;

  // Data status & sensor aktual (/smart_lamp/status)
  bool _actualLampOn = false;
  int _ldr = 0;
  bool _motion = false;
  String _ntpTime = '--:--:--';
  int _lastSeen = 0;

  int _offsetMs = 0; // selisih jam HP terhadap jam server Firebase
  bool _dragging = false; // true saat slider sedang digeser
  bool _gotStatus = false;
  String _error = '';

  @override
  void initState() {
    super.initState();

    final configuredUrl = DefaultFirebaseOptions.currentPlatform.databaseURL;
    final dbUrl = (configuredUrl != null && configuredUrl.isNotEmpty)
        ? configuredUrl
        : kFallbackDatabaseUrl;

    _db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: dbUrl,
    );
    _controlRef = _db.ref('smart_lamp/control');
    _statusRef = _db.ref('smart_lamp/status');

    _offsetSub = _db.ref('.info/serverTimeOffset').onValue.listen((e) {
      final v = e.snapshot.value;
      if (v is num) _offsetMs = v.toInt();
    });

    _controlSub = _controlRef.onValue.listen(
      _onControl,
      onError: (Object e) {
        if (mounted) setState(() => _error = 'Gagal membaca control: $e');
      },
    );

    _statusSub = _statusRef.onValue.listen(
      _onStatus,
      onError: (Object e) {
        if (mounted) setState(() => _error = 'Gagal membaca status: $e');
      },
    );

    // Hitung ulang status online/offline ESP32 secara berkala.
    _tick = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controlSub?.cancel();
    _statusSub?.cancel();
    _offsetSub?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  int _int(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

  bool _bool(Object? v, [bool fallback = false]) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    return fallback;
  }

  void _onControl(DatabaseEvent e) {
    final m = e.snapshot.value;
    if (!mounted || m is! Map) return;
    setState(() {
      _error = '';
      if (m['power'] != null) _power = _bool(m['power']);
      if (!_dragging && m['brightness'] != null) {
        _brightness = _int(m['brightness'], 100).toDouble().clamp(0.0, 100.0);
      }
      if (m['mode'] is String) _mode = m['mode'] as String;
      if (m['color'] is String) {
        final cleaned = (m['color'] as String).replaceAll('#', '').toUpperCase();
        if (cleaned.length == 6) _colorHex = cleaned;
      }
      if (m['on_hour'] != null) _onHour = _int(m['on_hour'], 18).clamp(0, 23);
      if (m['on_min'] != null) _onMin = _int(m['on_min'], 0).clamp(0, 59);
      if (m['off_hour'] != null) _offHour = _int(m['off_hour'], 23).clamp(0, 23);
      if (m['off_min'] != null) _offMin = _int(m['off_min'], 0).clamp(0, 59);
    });
  }

  void _onStatus(DatabaseEvent e) {
    final m = e.snapshot.value;
    if (!mounted) return;
    if (m is! Map) {
      setState(() => _gotStatus = false);
      return;
    }
    setState(() {
      _gotStatus = true;
      _error = '';
      _actualLampOn = _bool(m['lamp_on']);
      _ldr = _int(m['ldr']);
      _motion = _bool(m['motion']);
      _ntpTime = (m['time'] as String?) ?? '--:--:--';
      _lastSeen = _int(m['last_seen']);
    });
  }

  // ESP32 mengirim status tiap 3 detik; dianggap online jika update < 15 detik lalu.
  bool get _online =>
      _lastSeen > 0 &&
      (DateTime.now().millisecondsSinceEpoch + _offsetMs - _lastSeen) < 15000;

  bool get _isLampLit => _mode == 'manual' ? _power : _actualLampOn;

  Color _toColor(String hex) {
    final cleaned = hex.replaceAll('#', '');
    final v = int.tryParse('FF$cleaned', radix: 16);
    return Color(v ?? 0xFFFFFFFF);
  }

  String _fmtTime(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  Future<void> _send(Map<String, Object?> data) async {
    try {
      await _controlRef.update(data);
      if (mounted && _error.isNotEmpty) setState(() => _error = '');
    } catch (e) {
      if (mounted) setState(() => _error = 'Perintah gagal dikirim: $e');
    }
  }

  Future<void> _pickTime({required bool isOn}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: isOn ? _onHour : _offHour,
        minute: isOn ? _onMin : _offMin,
      ),
    );
    if (picked == null) return;

    setState(() {
      if (isOn) {
        _onHour = picked.hour;
        _onMin = picked.minute;
      } else {
        _offHour = picked.hour;
        _offMin = picked.minute;
      }
    });

    await _send({
      'on_hour': _onHour,
      'on_min': _onMin,
      'off_hour': _offHour,
      'off_min': _offMin,
    });
  }

  @override
  Widget build(BuildContext context) {
    final online = _online;
    final lampLit = _isLampLit;
    final lampColor = _toColor(_colorHex);

    final ldrStatus = _ldr < 1500
        ? 'Gelap'
        : _ldr > 2000
            ? 'Terang'
            : 'Redup';

    return Scaffold(
      appBar: AppBar(title: const Text('Smart Lamp ESP32')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ---- Status koneksi ----
          Card(
            child: ListTile(
              leading: Icon(
                online ? Icons.cloud_done : Icons.cloud_off,
                color: online ? Colors.green : Colors.red,
              ),
              title: Text(online ? 'ESP32 online' : 'ESP32 offline'),
              subtitle: Text(
                _error.isNotEmpty
                    ? _error
                    : !_gotStatus
                        ? 'Menunggu data dari ESP32...'
                        : online
                            ? 'Data diperbarui otomatis (NTP: $_ntpTime)'
                            : 'Perintah tetap tersimpan dan dijalankan saat ESP32 online',
              ),
            ),
          ),

          // ---- Saklar lampu ----
          Card(
            child: SwitchListTile(
              title: const Text('Lampu'),
              subtitle: Text(lampLit ? 'Status: Menyala' : 'Status: Mati'),
              secondary: Icon(
                lampLit ? Icons.lightbulb : Icons.lightbulb_outline,
                color: lampLit ? lampColor : null,
                size: 32,
              ),
              value: lampLit,
              onChanged: (v) {
                setState(() {
                  _power = v;
                  _actualLampOn = v;
                  _mode = 'manual';
                });
                _send({'power': v, 'mode': 'manual'});
              },
            ),
          ),

          // ---- Kecerahan dan warna ----
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kecerahan: ${_brightness.round()}%'),
                  Slider(
                    value: _brightness.clamp(0.0, 100.0),
                    min: 0,
                    max: 100,
                    divisions: 20,
                    label: '${_brightness.round()}%',
                    onChangeStart: (_) => _dragging = true,
                    onChanged: (v) => setState(() => _brightness = v),
                    onChangeEnd: (v) {
                      _dragging = false;
                      _send({'brightness': v.round()});
                    },
                  ),
                  const SizedBox(height: 8),
                  Text('Warna (#$_colorHex)'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final hex in _palette)
                        GestureDetector(
                          onTap: () {
                            setState(() => _colorHex = hex);
                            _send({'color': hex});
                          },
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: _toColor(hex),
                            child: _colorHex == hex
                                ? Icon(
                                    Icons.check,
                                    color: (hex == 'FFFFFF' || hex == 'FFD27D')
                                        ? Colors.black54
                                        : Colors.white,
                                  )
                                : null,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ---- Mode & Jadwal ----
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mode'),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'manual', label: Text('Manual')),
                      ButtonSegment(value: 'auto', label: Text('Auto')),
                      ButtonSegment(value: 'schedule', label: Text('Jadwal')),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) {
                      setState(() => _mode = s.first);
                      _send({'mode': s.first});
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    switch (_mode) {
                      'auto' =>
                        'Menyala saat gelap (LDR < 1500) dan ada gerakan PIR (tahan 2 menit).',
                      'schedule' =>
                        'Menyala sesuai jadwal (${_fmtTime(_onHour, _onMin)} - ${_fmtTime(_offHour, _offMin)} WITA).',
                      _ => 'Dikendalikan manual dari aplikasi atau tombol fisik.',
                    },
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const Divider(height: 24),
                  const Text('Atur Jadwal (WITA)'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isOn: true),
                          icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                          label: Text('ON ${_fmtTime(_onHour, _onMin)}'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(isOn: false),
                          icon: const Icon(Icons.nightlight_outlined, size: 18),
                          label: Text('OFF ${_fmtTime(_offHour, _offMin)}'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ---- Sensor ----
          Card(
            child: ListTile(
              leading: const Icon(Icons.sensors),
              title: const Text('Sensor'),
              subtitle: Text(
                'LDR: $_ldr ($ldrStatus)   |   Gerakan: ${_motion ? "Terdeteksi" : "Tidak ada"}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}