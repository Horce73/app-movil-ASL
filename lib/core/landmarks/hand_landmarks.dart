import 'dart:ui';

import 'package:flutter/material.dart';

enum HandPosePreset { openHand, fist, cShape, pointing, flat, pinch }

class HandLandmarkData {
  const HandLandmarkData({required this.points});

  final List<Offset> points;

  static const List<List<int>> fingerChains = [
    [0, 1, 2, 3, 4],
    [0, 5, 6, 7, 8],
    [0, 9, 10, 11, 12],
    [0, 13, 14, 15, 16],
    [0, 17, 18, 19, 20],
  ];

  static const List<Color> fingerColors = [
    Color(0xFFF97316),
    Color(0xFF22C55E),
    Color(0xFF3B82F6),
    Color(0xFFEAB308),
    Color(0xFFEC4899),
  ];

  factory HandLandmarkData.forPreset(HandPosePreset preset) {
    switch (preset) {
      case HandPosePreset.fist:
        return HandLandmarkData(points: _fist);
      case HandPosePreset.cShape:
        return HandLandmarkData(points: _cShape);
      case HandPosePreset.pointing:
        return HandLandmarkData(points: _pointing);
      case HandPosePreset.flat:
        return HandLandmarkData(points: _flat);
      case HandPosePreset.pinch:
        return HandLandmarkData(points: _pinch);
      case HandPosePreset.openHand:
        return HandLandmarkData(points: _openHand);
    }
  }

  static const List<Offset> _openHand = [
    Offset(0.50, 0.86),
    Offset(0.40, 0.76),
    Offset(0.33, 0.67),
    Offset(0.29, 0.58),
    Offset(0.25, 0.50),
    Offset(0.46, 0.67),
    Offset(0.45, 0.54),
    Offset(0.45, 0.42),
    Offset(0.44, 0.30),
    Offset(0.54, 0.66),
    Offset(0.55, 0.52),
    Offset(0.56, 0.39),
    Offset(0.57, 0.27),
    Offset(0.62, 0.70),
    Offset(0.66, 0.57),
    Offset(0.69, 0.46),
    Offset(0.71, 0.36),
    Offset(0.69, 0.76),
    Offset(0.75, 0.67),
    Offset(0.80, 0.60),
    Offset(0.84, 0.53),
  ];

  static const List<Offset> _fist = [
    Offset(0.50, 0.84),
    Offset(0.43, 0.77),
    Offset(0.38, 0.71),
    Offset(0.36, 0.69),
    Offset(0.34, 0.68),
    Offset(0.47, 0.68),
    Offset(0.47, 0.62),
    Offset(0.47, 0.59),
    Offset(0.47, 0.57),
    Offset(0.54, 0.67),
    Offset(0.55, 0.61),
    Offset(0.55, 0.58),
    Offset(0.55, 0.56),
    Offset(0.60, 0.69),
    Offset(0.62, 0.64),
    Offset(0.63, 0.61),
    Offset(0.64, 0.59),
    Offset(0.65, 0.73),
    Offset(0.68, 0.69),
    Offset(0.70, 0.66),
    Offset(0.72, 0.64),
  ];

  static const List<Offset> _cShape = [
    Offset(0.48, 0.86),
    Offset(0.38, 0.76),
    Offset(0.31, 0.68),
    Offset(0.29, 0.61),
    Offset(0.30, 0.55),
    Offset(0.48, 0.67),
    Offset(0.49, 0.55),
    Offset(0.52, 0.45),
    Offset(0.56, 0.38),
    Offset(0.56, 0.66),
    Offset(0.59, 0.54),
    Offset(0.63, 0.45),
    Offset(0.67, 0.39),
    Offset(0.63, 0.69),
    Offset(0.68, 0.59),
    Offset(0.72, 0.51),
    Offset(0.75, 0.46),
    Offset(0.69, 0.76),
    Offset(0.75, 0.68),
    Offset(0.79, 0.62),
    Offset(0.81, 0.58),
  ];

  static const List<Offset> _pointing = [
    Offset(0.50, 0.85),
    Offset(0.41, 0.76),
    Offset(0.34, 0.69),
    Offset(0.31, 0.64),
    Offset(0.29, 0.60),
    Offset(0.47, 0.67),
    Offset(0.45, 0.54),
    Offset(0.44, 0.42),
    Offset(0.43, 0.30),
    Offset(0.54, 0.67),
    Offset(0.55, 0.62),
    Offset(0.55, 0.60),
    Offset(0.55, 0.58),
    Offset(0.60, 0.69),
    Offset(0.62, 0.64),
    Offset(0.63, 0.61),
    Offset(0.64, 0.58),
    Offset(0.66, 0.74),
    Offset(0.69, 0.70),
    Offset(0.71, 0.67),
    Offset(0.73, 0.64),
  ];

  static const List<Offset> _flat = [
    Offset(0.50, 0.86),
    Offset(0.41, 0.78),
    Offset(0.34, 0.70),
    Offset(0.31, 0.63),
    Offset(0.29, 0.57),
    Offset(0.46, 0.69),
    Offset(0.45, 0.58),
    Offset(0.44, 0.48),
    Offset(0.43, 0.38),
    Offset(0.54, 0.68),
    Offset(0.55, 0.57),
    Offset(0.56, 0.47),
    Offset(0.57, 0.37),
    Offset(0.62, 0.70),
    Offset(0.65, 0.60),
    Offset(0.67, 0.51),
    Offset(0.69, 0.43),
    Offset(0.68, 0.74),
    Offset(0.72, 0.66),
    Offset(0.76, 0.59),
    Offset(0.79, 0.53),
  ];

  static const List<Offset> _pinch = [
    Offset(0.50, 0.85),
    Offset(0.41, 0.76),
    Offset(0.35, 0.67),
    Offset(0.32, 0.58),
    Offset(0.40, 0.48),
    Offset(0.47, 0.66),
    Offset(0.46, 0.56),
    Offset(0.45, 0.49),
    Offset(0.41, 0.48),
    Offset(0.54, 0.67),
    Offset(0.56, 0.62),
    Offset(0.57, 0.60),
    Offset(0.57, 0.58),
    Offset(0.60, 0.69),
    Offset(0.62, 0.64),
    Offset(0.63, 0.61),
    Offset(0.64, 0.58),
    Offset(0.66, 0.74),
    Offset(0.69, 0.70),
    Offset(0.71, 0.67),
    Offset(0.73, 0.64),
  ];
}
