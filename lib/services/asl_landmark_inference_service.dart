import 'dart:math' as math;
import 'dart:typed_data';

import 'package:hand_landmarker/hand_landmarker.dart' as hand;
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class AslLandmarkInferenceException implements Exception {
  const AslLandmarkInferenceException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'AslLandmarkInferenceException($code): $message';
}

class AslPrediction {
  const AslPrediction({required this.label, required this.probability});

  final String label;
  final double probability;
}

/// Servicio de inferencia para reconocimiento de letras ASL usando landmarks.
/// Preprocesa landmarks MediaPipe y realiza predicción con modelo TFLite.
class AslLandmarkInferenceService {
  Interpreter? _interpreter;
  List<String> _labels = const [];
  int _outputClasses = 0;
  bool _outputFloat = true;

  bool get isReady => _interpreter != null;

  Future<void> load({
    String modelAsset = 'assets/asl_landmark_model.tflite',
    String labelsAsset = 'assets/labels.txt',
  }) async {
    try {
      await rootBundle.load(modelAsset);
      await rootBundle.loadString(labelsAsset);
    } catch (_) {
      throw const AslLandmarkInferenceException(
        'asset_not_found',
        'No se encontro el modelo o labels en assets.',
      );
    }

    try {
      final options = InterpreterOptions()..threads = 2;
      _interpreter = await Interpreter.fromAsset(modelAsset, options: options);
    } catch (error) {
      throw AslLandmarkInferenceException(
        'model_load_failed',
        'No se pudo cargar el modelo landmarks TFLite: $error',
      );
    }

    _labels = await _loadLabels(labelsAsset);
    _readTensorMetadata();
  }

  Future<List<String>> _loadLabels(String labelsAsset) async {
    final raw = await rootBundle.loadString(labelsAsset);
    final result = raw
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    if (result.isEmpty) {
      throw const AslLandmarkInferenceException(
        'model_load_failed',
        'El archivo de labels esta vacio.',
      );
    }

    return result;
  }

  void _readTensorMetadata() {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw const AslLandmarkInferenceException(
        'model_not_loaded',
        'El modelo no esta cargado.',
      );
    }

    final inputTensor = interpreter.getInputTensor(0);
    final outputTensor = interpreter.getOutputTensor(0);

    final inputShape = inputTensor.shape;
    final inputFeatureSize = inputShape.isEmpty ? -1 : inputShape.last;

    print('DEBUG ASL Model Load:');
    print('  Input shape: $inputShape');
    print('  Output shape: ${outputTensor.shape}');
    print('  Output type: ${outputTensor.type}');

    if (inputFeatureSize != 63) {
      throw AslLandmarkInferenceException(
        'invalid_dimensions',
        'Shape de entrada no soportado: $inputShape. Se esperaba [1, 63].',
      );
    }

    final outputShape = outputTensor.shape;
    _outputClasses = outputShape.isEmpty ? 0 : outputShape.last;
    if (_outputClasses <= 0) {
      throw AslLandmarkInferenceException(
        'invalid_dimensions',
        'Shape de salida invalido: $outputShape.',
      );
    }

    _outputFloat = outputTensor.type == TensorType.float32;
    print('  Output classes: $_outputClasses');
    print('  Output is float: $_outputFloat');
  }

  /// Realiza inferencia directa desde landmarks mediapipe.
  /// Preprocesa: centrado en muñeca + normalización por máxima norma.
  List<AslPrediction> inferFromLandmarks(List<hand.Landmark> landmarks) {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw const AslLandmarkInferenceException(
        'model_not_loaded',
        'El modelo no esta cargado.',
      );
    }

    if (landmarks.length != 21) {
      throw AslLandmarkInferenceException(
        'invalid_landmarks',
        'Se esperaban 21 landmarks, se recibieron ${landmarks.length}.',
      );
    }

    // Preprocesar landmarks
    final features = _preprocessLandmarks(landmarks);

    // Ejecutar modelo
    final output = _outputFloat
        ? [List<double>.filled(_outputClasses, 0)]
        : [List<int>.filled(_outputClasses, 0)];

    interpreter.run([features], output);

    // Debug: print valores detallados
    print('DEBUG ASL Inference:');
    print('  Features shape: [1, 63]');
    print('  Features[0..5]: ${features.sublist(0, 6)}');
    print('  Features[6..11]: ${features.sublist(6, 12)}');
    print(
      '  Max feature value: ${features.reduce((a, b) => a.abs() > b.abs() ? a : b)}',
    );
    print(
      '  Min feature value: ${features.reduce((a, b) => a.abs() < b.abs() ? a : b)}',
    );

    final outputList = output[0] as List;
    print('  Output shape: [1, $_outputClasses]');
    print('  Output[0..4]: ${outputList.sublist(0, 5)}');
    print('  Output is float: $_outputFloat');
    print('  Output dtype: ${outputList.first.runtimeType}');

    // Procesar salida
    final scores = _extractAndNormalizeScores(output);
    final topResults = _getTopKResults(scores, k: 3);

    print(
      '  Top result: ${topResults.isNotEmpty ? topResults[0].label : 'none'}',
    );

    return topResults;
  }

  /// Preprocesa 21 landmarks MediaPipe en vector de 63 features.
  /// Sigue exactamente el algoritmo Python:
  /// 1. Detectar handedness y canonicalizar (espejo X si LEFT)
  /// 2. Centrar en muñeca (landmark 0)
  /// 3. Normalizar por máxima norma L2
  /// 4. Aplanar a vector 1D de 63 valores
  Float32List _preprocessLandmarks(List<hand.Landmark> landmarks) {
    // Extraer coordenadas x,y,z como lista de listas
    final pointData = List<List<double>>.generate(
      21,
      (i) => [
        landmarks[i].x.toDouble(),
        landmarks[i].y.toDouble(),
        landmarks[i].z.toDouble(),
      ],
    );

    // PASO 0: Detectar handedness basado en geometría
    // (MediaPipe no expone handedness en hand_landmarker v2.2.0 para Dart)
    final isLeftHand = _detectHandedness(landmarks);

    print('DEBUG Preprocessing: isLeftHand = $isLeftHand');

    // PASO 1: CANONICALIZAR - espejado si es mano izquierda
    if (isLeftHand) {
      for (int i = 0; i < 21; i++) {
        pointData[i][0] *= -1.0; // Invertir eje X
      }
      print('DEBUG Canonicalizado: invertido eje X');
    }

    // PASO 2: Centrar en muñeca (landmark 0)
    final wristX = pointData[0][0];
    final wristY = pointData[0][1];
    final wristZ = pointData[0][2];

    for (int i = 0; i < 21; i++) {
      pointData[i][0] -= wristX;
      pointData[i][1] -= wristY;
      pointData[i][2] -= wristZ;
    }

    // PASO 3: Calcular máxima norma L2 de todos los puntos
    double maxNorm = 0.0;
    for (int i = 0; i < 21; i++) {
      final x = pointData[i][0];
      final y = pointData[i][1];
      final z = pointData[i][2];
      final norm = math.sqrt(x * x + y * y + z * z);
      if (norm > maxNorm) {
        maxNorm = norm;
      }
    }

    // PASO 4: Normalizar dividiendo por máxima norma
    if (maxNorm > 1e-6) {
      for (int i = 0; i < 21; i++) {
        pointData[i][0] /= maxNorm;
        pointData[i][1] /= maxNorm;
        pointData[i][2] /= maxNorm;
      }
    }

    // PASO 5: Aplanar a Float32List (21 puntos × 3 coords = 63 valores)
    final features = Float32List(63);
    int idx = 0;
    for (int i = 0; i < 21; i++) {
      features[idx++] = pointData[i][0];
      features[idx++] = pointData[i][1];
      features[idx++] = pointData[i][2];
    }

    print('DEBUG MaxNorm: $maxNorm');
    return features;
  }

  /// Detecta si la mano es LEFT o RIGHT basado en geometría.
  /// LEFT: pulgar (landmark 4) tiene X menor que otros dedos
  /// RIGHT: pulgar tiene X mayor que otros dedos
  /// (Válido porque MediaPipe retorna coordenadas normalizadas 0-1)
  bool _detectHandedness(List<hand.Landmark> landmarks) {
    // Comparar posición X del pulgar (landmark 4) con otros dedos
    final thumbX = landmarks[4].x;

    // Comparar con índice (landmark 8), corazón (landmark 12), anular (landmark 16), meñique (landmark 20)
    final otherFingersAvgX =
        (landmarks[8].x + landmarks[12].x + landmarks[16].x + landmarks[20].x) /
        4.0;

    // Si pulgar está a la izquierda del promedio de otros dedos → mano izquierda
    return thumbX < otherFingersAvgX;
  }

  /// Extrae scores de la salida del modelo y los normaliza.
  /// Si la salida no está en rango [0,1], aplica softmax.
  List<double> _extractAndNormalizeScores(Object output) {
    final list = output as List;
    final first = list.first as List;

    // Convertir a double según tipo de tensor
    List<double> scores = first.map((v) => (v as num).toDouble()).toList();

    // Validar si ya son probabilidades normalizadas
    final inRange = scores.every((s) => s >= 0 && s <= 1);
    final sum = scores.fold<double>(0, (a, b) => a + b);
    final isSumValid = sum > 0.95 && sum < 1.05;

    // Si no están normalizadas, aplicar softmax
    if (!inRange || !isSumValid) {
      scores = _softmax(scores);
    }

    return scores;
  }

  /// Calcula softmax de una lista de valores.
  /// Utiliza el truco del máximo para estabilidad numérica.
  List<double> _softmax(List<double> logits) {
    final maxLogit = logits.reduce(math.max);
    final expValues = logits.map((v) => math.exp(v - maxLogit)).toList();
    final sumExp = expValues.fold<double>(0, (a, b) => a + b);

    if (sumExp == 0 || sumExp.isNaN) {
      return List<double>.filled(logits.length, 0);
    }

    return expValues.map((e) => e / sumExp).toList();
  }

  /// Obtiene los top-K resultados ordenados por score.
  List<AslPrediction> _getTopKResults(List<double> scores, {required int k}) {
    // Crear pares (índice, score)
    final indexed = List.generate(
      scores.length,
      (i) => _ScoreIndexPair(index: i, score: scores[i]),
    );

    // Ordenar descendente por score
    indexed.sort((a, b) => b.score.compareTo(a.score));

    // Tomar top-K y convertir a predicciones
    return indexed.take(k).map((entry) {
      final label = entry.index < _labels.length
          ? _labels[entry.index]
          : 'class_${entry.index}';
      return AslPrediction(label: label, probability: entry.score);
    }).toList();
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}

class _ScoreIndexPair {
  _ScoreIndexPair({required this.index, required this.score});
  final int index;
  final double score;
}
