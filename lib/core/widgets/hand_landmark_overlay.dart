import 'package:flutter/material.dart';

import '../landmarks/hand_landmarks.dart';

class HandLandmarkOverlay extends StatelessWidget {
  const HandLandmarkOverlay({
    super.key,
    this.preset,
    this.normalizedPoints,
    this.mirrored = true,
  }) : assert(
         (preset != null) ^ (normalizedPoints != null),
         'Debes pasar preset o normalizedPoints, pero no ambos.',
       );

  final HandPosePreset? preset;
  final List<Offset>? normalizedPoints;
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final data = normalizedPoints != null
        ? HandLandmarkData(points: normalizedPoints!)
        : HandLandmarkData.forPreset(preset!);

    return CustomPaint(
      painter: _HandLandmarkPainter(data: data, mirrored: mirrored),
    );
  }
}

class _HandLandmarkPainter extends CustomPainter {
  const _HandLandmarkPainter({required this.data, required this.mirrored});

  final HandLandmarkData data;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    final pointPaint = Paint()..style = PaintingStyle.fill;

    final points = data.points.map((point) {
      final x = mirrored ? (1.0 - point.dx) : point.dx;
      return Offset(x * size.width, point.dy * size.height);
    }).toList();

    for (
      int finger = 0;
      finger < HandLandmarkData.fingerChains.length;
      finger++
    ) {
      final chain = HandLandmarkData.fingerChains[finger];
      final color = HandLandmarkData.fingerColors[finger];
      final linePaint = Paint()
        ..color = color.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 4.5;

      for (int i = 0; i < chain.length - 1; i++) {
        canvas.drawLine(points[chain[i]], points[chain[i + 1]], linePaint);
      }
    }

    for (
      int finger = 0;
      finger < HandLandmarkData.fingerChains.length;
      finger++
    ) {
      final chain = HandLandmarkData.fingerChains[finger];
      final color = HandLandmarkData.fingerColors[finger];

      for (final idx in chain) {
        pointPaint.color = Colors.white;
        canvas.drawCircle(points[idx], 5.2, pointPaint);

        pointPaint.color = color;
        canvas.drawCircle(points[idx], 3.2, pointPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HandLandmarkPainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.mirrored != mirrored;
  }
}
