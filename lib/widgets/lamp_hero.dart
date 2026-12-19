import 'package:flutter/material.dart';

/// Visual lampu di bagian atas: warna dan cahaya mengikuti kondisi lampu.
class LampHero extends StatelessWidget {
  const LampHero({
    super.key,
    required this.on,
    required this.color,
    required this.brightness,
    required this.mode,
  });

  final bool on;
  final Color color;
  final double brightness; // 0-100
  final String mode;

  String get _modeLabel => switch (mode) {
        'auto' => 'Mode otomatis',
        'schedule' => 'Mode jadwal',
        _ => 'Mode manual',
      };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final glow = on ? brightness / 100 : 0.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      height: 200,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: RadialGradient(
          radius: 0.95,
          colors: [
            color.withAlpha((30 + 150 * glow).round()),
            cs.surfaceContainerHighest,
          ],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            on ? Icons.lightbulb : Icons.lightbulb_outline,
            size: 84,
            color: on ? color : cs.onSurfaceVariant,
            shadows: on
                ? [Shadow(color: color.withAlpha((200 * glow).round()), blurRadius: 40)]
                : null,
          ),
          const SizedBox(height: 12),
          Text(
            on ? 'Menyala  ${brightness.round()}%' : 'Mati',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(_modeLabel, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
