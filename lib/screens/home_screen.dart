import 'dart:async';

import 'package:flutter/material.dart';

import '../models/lamp_state.dart';
import '../services/lamp_service.dart';
import '../widgets/lamp_hero.dart';
import '../widgets/sensor_panel.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _palette = <String>[
    'FFFFFF', 'FF0000', '00FF00', '0000FF', 'FF8800', '9C27B0',
  ];

  final _service = LampService.instance;
  StreamSubscription<LampState?>? _stateSub;
  StreamSubscription<int>? _offsetSub;
  Timer? _tick;

  LampState _s = LampState.initial;
  double _slider = 100;
  bool _hasData = false;
  bool _dragging = false;
  int _offsetMs = 0;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _offsetSub = _service.serverOffset.listen((v) => _offsetMs = v);
    _stateSub = _service.stateStream.listen(
      (s) {
        if (!mounted) return;
        setState(() {
          _error = '';
          _hasData = s != null;
          if (s != null) {
            _s = s;
            if (!_dragging) _slider = s.brightness.toDouble();
          }
        });
      },
      onError: (Object e) {
        if (mounted) setState(() => _error = 'Gagal membaca data: $e');
      },
    );
    // Hitung ulang status online/offline secara berkala.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _offsetSub?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  bool get _online =>
      _hasData &&
      _s.lastSeen > 0 &&
      DateTime.now().millisecondsSinceEpoch + _offsetMs - _s.lastSeen < 15000;

  Future<void> _send(Map<String, Object?> data) async {
    try {
      await _service.send(data);
      if (mounted && _error.isNotEmpty) setState(() => _error = '');
    } catch (e) {
      if (mounted) setState(() => _error = 'Perintah gagal dikirim: $e');
    }
  }

  void _togglePower() {
    final next = !_s.power;
    setState(() => _s = _s.copyWith(power: next, mode: 'manual'));
    _send({'power': next ? 1 : 0, 'mode': 'manual'});
  }

  void _setColor(String hex) {
    setState(() => _s = _s.copyWith(colorHex: hex));
    _send({'color': hex});
  }

  void _setMode(String mode) {
    setState(() => _s = _s.copyWith(mode: mode));
    _send({'mode': mode});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Lamp'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _StatusChip(online: _online),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (_error.isNotEmpty)
            Card(
              color: cs.errorContainer,
              child: ListTile(
                leading: Icon(Icons.error_outline, color: cs.onErrorContainer),
                title: Text(_error, style: TextStyle(color: cs.onErrorContainer)),
              ),
            ),
          LampHero(
            on: _s.power,
            color: _s.color,
            brightness: _slider,
            mode: _s.mode,
          ),
          const SizedBox(height: 16),

          // ---- Tombol power ----
          SizedBox(
            height: 56,
            child: _s.power
                ? FilledButton.icon(
                    onPressed: _togglePower,
                    icon: const Icon(Icons.power_settings_new),
                    label: const Text('Matikan lampu'),
                  )
                : FilledButton.tonalIcon(
                    onPressed: _togglePower,
                    icon: const Icon(Icons.power_settings_new),
                    label: const Text('Nyalakan lampu'),
                  ),
          ),
          if (_hasData && !_online)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'ESP32 sedang offline. Perintah tetap tersimpan dan dijalankan saat ESP32 online.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (!_hasData && _error.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Menunggu data dari ESP32...',
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          const SizedBox(height: 16),

          // ---- Kecerahan ----
          _Section(
            title: 'Kecerahan',
            trailing: Text('${_slider.round()}%'),
            child: Row(children: [
              const Icon(Icons.brightness_low),
              Expanded(
                child: Slider(
                  value: _slider,
                  min: 0,
                  max: 100,
                  divisions: 20,
                  label: '${_slider.round()}%',
                  onChangeStart: (_) => _dragging = true,
                  onChanged: (v) => setState(() => _slider = v),
                  onChangeEnd: (v) {
                    _dragging = false;
                    setState(() => _s = _s.copyWith(brightness: v.round()));
                    _send({'brightness': v.round()});
                  },
                ),
              ),
              const Icon(Icons.brightness_high),
            ]),
          ),

          // ---- Warna ----
          _Section(
            title: 'Warna',
            child: Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                for (final hex in _palette)
                  GestureDetector(
                    onTap: () => _setColor(hex),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colorFromHex(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _s.colorHex == hex ? cs.primary : cs.outlineVariant,
                          width: _s.colorHex == hex ? 3 : 1,
                        ),
                      ),
                      child: _s.colorHex == hex
                          ? Icon(Icons.check,
                              color: hex == 'FFFFFF' ? Colors.black54 : Colors.white)
                          : null,
                    ),
                  ),
              ],
            ),
          ),

          // ---- Mode ----
          _Section(
            title: 'Mode',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                          value: 'manual',
                          icon: Icon(Icons.touch_app),
                          label: Text('Manual')),
                      ButtonSegment(
                          value: 'auto',
                          icon: Icon(Icons.auto_mode),
                          label: Text('Auto')),
                      ButtonSegment(
                          value: 'schedule',
                          icon: Icon(Icons.schedule),
                          label: Text('Jadwal')),
                    ],
                    selected: {_s.mode},
                    onSelectionChanged: (sel) => _setMode(sel.first),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  switch (_s.mode) {
                    'auto' => 'Menyala saat gelap dan ada gerakan, mati setelah 2 menit tanpa gerakan.',
                    'schedule' => 'Menyala sesuai jadwal harian (18.00 - 23.00).',
                    _ => 'Dikendalikan manual dari aplikasi atau tombol di lampu.',
                  },
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),

          // ---- Sensor ----
          _Section(
            title: 'Sensor',
            child: SensorPanel(ldr: _s.ldr, motion: _s.motion),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
                  ),
                  ?trailing,
                ]),
                const SizedBox(height: 8),
                child,
              ],
            ),
          ),
        ),
      );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final color = online ? Colors.green : Colors.red;
    return Chip(
      avatar: Icon(online ? Icons.cloud_done : Icons.cloud_off, size: 18, color: color),
      label: Text(online ? 'Online' : 'Offline'),
      visualDensity: VisualDensity.compact,
    );
  }
}
