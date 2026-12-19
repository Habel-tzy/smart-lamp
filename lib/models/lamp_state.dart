import 'package:flutter/material.dart';

/// Kondisi lampu yang dibaca dari /lamp/state di Firebase.
class LampState {
  final bool power;
  final int brightness; // 0-100
  final String mode; // manual | auto | schedule
  final String colorHex; // RRGGBB
  final int ldr;
  final bool motion;
  final int lastSeen; // timestamp server (ms)

  const LampState({
    required this.power,
    required this.brightness,
    required this.mode,
    required this.colorHex,
    required this.ldr,
    required this.motion,
    required this.lastSeen,
  });

  static const initial = LampState(
    power: false,
    brightness: 100,
    mode: 'manual',
    colorHex: 'FFFFFF',
    ldr: 0,
    motion: false,
    lastSeen: 0,
  );

  factory LampState.fromMap(Map<Object?, Object?> m) {
    int i(Object? v, [int d = 0]) => v is num ? v.toInt() : d;
    return LampState(
      power: i(m['power']) == 1,
      brightness: i(m['brightness'], 100).clamp(0, 100),
      mode: (m['mode'] as String?) ?? 'manual',
      colorHex: ((m['color'] as String?) ?? 'FFFFFF').toUpperCase(),
      ldr: i(m['ldr']),
      motion: i(m['motion']) == 1,
      lastSeen: i(m['lastSeen']),
    );
  }

  Color get color => colorFromHex(colorHex);

  LampState copyWith({
    bool? power,
    int? brightness,
    String? mode,
    String? colorHex,
  }) =>
      LampState(
        power: power ?? this.power,
        brightness: brightness ?? this.brightness,
        mode: mode ?? this.mode,
        colorHex: colorHex ?? this.colorHex,
        ldr: ldr,
        motion: motion,
        lastSeen: lastSeen,
      );
}

Color colorFromHex(String hex) =>
    Color(int.tryParse('FF$hex', radix: 16) ?? 0xFFFFFFFF);
