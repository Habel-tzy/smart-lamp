import 'package:flutter/material.dart';

/// Menampilkan nilai sensor LDR dan status gerakan PIR.
class SensorPanel extends StatelessWidget {
  const SensorPanel({super.key, required this.ldr, required this.motion});

  final int ldr; // 0-4095 (ADC 12 bit)
  final bool motion;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.wb_sunny_outlined, size: 18),
                const SizedBox(width: 6),
                Text('Cahaya (LDR)', style: text.labelLarge),
              ]),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (ldr / 4095).clamp(0.0, 1.0),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 4),
              Text('Nilai ADC: $ldr', style: text.bodySmall),
            ],
          ),
        ),
        const SizedBox(width: 24),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.directions_walk, size: 18),
              const SizedBox(width: 6),
              Text('Gerakan (PIR)', style: text.labelLarge),
            ]),
            const SizedBox(height: 8),
            Chip(
              label: Text(motion ? 'Terdeteksi' : 'Tidak ada'),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ],
    );
  }
}
