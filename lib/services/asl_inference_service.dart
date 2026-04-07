import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class AslInferenceException implements Exception {
  const AslInferenceException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'AslInferenceException($code): $message';
}

class AslPrediction {
  const AslPrediction({required this.label, required this.probability});

  final String label;
  final double probability;
}

class AslInferenceService {
  Interpreter? _interpreter;
  List<String> _labels = const [];

  int _inputHeight = 224;
  int _inputWidth = 224;
  int _inputChannels = 3;
  int _outputClasses = 0;
  bool _outputFloat = true;

  bool get isReady => _interpreter != null;
  List<String> get labels => _labels;

  Future<void> load({
    String modelAsset = 'assets/asl_model.tflite',
    String labelsAsset = 'assets/labels.txt',
  }) async {
    try {
      await rootBundle.load(modelAsset);
      await rootBundle.loadString(labelsAsset);
    } on FlutterError {
      throw const AslInferenceException(
        'asset_not_found',
        'No se encontro el modelo o labels en assets.',
      );
    }

    try {
      final options = InterpreterOptions()..threads = 2;
      _interpreter = await Interpreter.fromAsset(modelAsset, options: options);
    } catch (error) {
      throw AslInferenceException(
        'model_load_failed',
        'No se pudo cargar el modelo TFLite: $error',
      );
    }

    final parsedLabels = await _loadLabels(labelsAsset);
    _labels = parsedLabels;

    _readTensorMetadata();
  }

  Future<List<AslPrediction>> inferFromImageBytes(Uint8List imageBytes) async {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw const AslInferenceException(
        'model_not_loaded',
        'El modelo no esta cargado.',
      );
    }

    final preprocessed = await Isolate.run(
      () => _preprocessEncodedImage(
        imageBytes,
        targetWidth: _inputWidth,
        targetHeight: _inputHeight,
      ),
    );

    return _runInference(interpreter, preprocessed);
  }

  Future<List<AslPrediction>> inferFromCameraImage(
    CameraImage cameraImage,
  ) async {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw const AslInferenceException(
        'model_not_loaded',
        'El modelo no esta cargado.',
      );
    }

    if (cameraImage.planes.length < 3) {
      throw const AslInferenceException(
        'invalid_dimensions',
        'Frame de camara no tiene formato YUV420 esperado.',
      );
    }

    final cameraFrame = _CameraFrameData(
      width: cameraImage.width,
      height: cameraImage.height,
      yPlane: Uint8List.fromList(cameraImage.planes[0].bytes),
      uPlane: Uint8List.fromList(cameraImage.planes[1].bytes),
      vPlane: Uint8List.fromList(cameraImage.planes[2].bytes),
      yRowStride: cameraImage.planes[0].bytesPerRow,
      uRowStride: cameraImage.planes[1].bytesPerRow,
      uvPixelStride: cameraImage.planes[1].bytesPerPixel ?? 1,
    );

    final preprocessed = await Isolate.run(
      () => _preprocessCameraFrame(
        cameraFrame,
        targetWidth: _inputWidth,
        targetHeight: _inputHeight,
      ),
    );

    return _runInference(interpreter, preprocessed);
  }

  Future<List<String>> _loadLabels(String labelsAsset) async {
    final raw = await rootBundle.loadString(labelsAsset);
    final result = raw
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .map((line) => line.replaceFirst(RegExp(r'^\d+\s+'), ''))
        .toList();

    if (result.isEmpty) {
      throw const AslInferenceException(
        'model_load_failed',
        'El archivo de labels esta vacio.',
      );
    }

    return result;
  }

  void _readTensorMetadata() {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw const AslInferenceException(
        'model_not_loaded',
        'El modelo no esta cargado.',
      );
    }

    final inputTensor = interpreter.getInputTensor(0);
    final outputTensor = interpreter.getOutputTensor(0);

    final inputShape = inputTensor.shape;
    if (inputShape.length != 4 || inputShape[0] != 1) {
      throw AslInferenceException(
        'invalid_dimensions',
        'Shape de entrada no soportado: $inputShape. Se esperaba [1,H,W,3].',
      );
    }

    _inputHeight = inputShape[1];
    _inputWidth = inputShape[2];
    _inputChannels = inputShape[3];

    if (_inputChannels != 3) {
      throw AslInferenceException(
        'invalid_dimensions',
        'Canales de entrada invalidos: $_inputChannels. Se esperaba 3 (RGB).',
      );
    }

    final outputShape = outputTensor.shape;
    _outputClasses = outputShape.isEmpty ? 0 : outputShape.last;
    if (_outputClasses <= 0) {
      throw AslInferenceException(
        'invalid_dimensions',
        'Shape de salida invalido: $outputShape.',
      );
    }

    _outputFloat = outputTensor.type == TensorType.float32;
  }

  List<AslPrediction> _runInference(
    Interpreter interpreter,
    Float32List inputFlat,
  ) {
    final input = _toInputTensor(inputFlat);
    final output = _outputFloat
        ? [List<double>.filled(_outputClasses, 0)]
        : [List<int>.filled(_outputClasses, 0)];

    interpreter.run(input, output);

    final scores = _normalizeOutputScores(output);
    final top = _topK(scores, 3);

    return top
        .map(
          (entry) => AslPrediction(
            label: entry.index < _labels.length
                ? _labels[entry.index]
                : 'class_${entry.index}',
            probability: entry.score,
          ),
        )
        .toList();
  }

  Object _toInputTensor(Float32List flat) {
    int cursor = 0;
    return [
      List.generate(_inputHeight, (_) {
        return List.generate(_inputWidth, (_) {
          return List.generate(_inputChannels, (_) => flat[cursor++]);
        });
      }),
    ];
  }

  List<double> _normalizeOutputScores(Object outputRaw) {
    final first = (outputRaw as List).first as List;

    List<double> scores;
    if (_outputFloat) {
      scores = first.map((value) => (value as num).toDouble()).toList();
    } else {
      scores = first.map((value) => (value as num).toDouble() / 255.0).toList();
    }

    final allInRange = scores.every((value) => value >= 0 && value <= 1);
    final sum = scores.fold<double>(0, (acc, value) => acc + value);

    // Si el modelo devuelve logits, se aplica softmax para convertir a probabilidad.
    if (!allInRange || (sum < 0.95 || sum > 1.05)) {
      scores = _softmax(scores);
    }

    return scores;
  }

  List<double> _softmax(List<double> values) {
    final maxValue = values.reduce(math.max);
    final expValues = values
        .map((value) => math.exp(value - maxValue))
        .toList();
    final sum = expValues.fold<double>(0, (acc, value) => acc + value);
    if (sum == 0) {
      return List<double>.filled(values.length, 0);
    }
    return expValues.map((value) => value / sum).toList();
  }

  List<_ScoredIndex> _topK(List<double> scores, int k) {
    final indexed = List.generate(
      scores.length,
      (index) => _ScoredIndex(index: index, score: scores[index]),
    );
    indexed.sort((a, b) => b.score.compareTo(a.score));
    return indexed.take(k).toList();
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}

class _ScoredIndex {
  const _ScoredIndex({required this.index, required this.score});

  final int index;
  final double score;
}

class _CameraFrameData {
  const _CameraFrameData({
    required this.width,
    required this.height,
    required this.yPlane,
    required this.uPlane,
    required this.vPlane,
    required this.yRowStride,
    required this.uRowStride,
    required this.uvPixelStride,
  });

  final int width;
  final int height;
  final Uint8List yPlane;
  final Uint8List uPlane;
  final Uint8List vPlane;
  final int yRowStride;
  final int uRowStride;
  final int uvPixelStride;
}

Float32List _preprocessEncodedImage(
  Uint8List bytes, {
  required int targetWidth,
  required int targetHeight,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const AslInferenceException(
      'invalid_dimensions',
      'No se pudo decodificar la imagen seleccionada.',
    );
  }

  final resized = img.copyResize(
    decoded,
    width: targetWidth,
    height: targetHeight,
    interpolation: img.Interpolation.linear,
  );

  return _imageToNormalizedFloat32(resized);
}

Float32List _preprocessCameraFrame(
  _CameraFrameData frame, {
  required int targetWidth,
  required int targetHeight,
}) {
  final rgb = img.Image(width: frame.width, height: frame.height);

  for (int y = 0; y < frame.height; y++) {
    for (int x = 0; x < frame.width; x++) {
      final yIndex = y * frame.yRowStride + x;
      final uvIndex =
          frame.uRowStride * (y >> 1) + frame.uvPixelStride * (x >> 1);

      final yp = frame.yPlane[yIndex];
      final up = frame.uPlane[uvIndex];
      final vp = frame.vPlane[uvIndex];

      final r = (yp + 1.402 * (vp - 128)).round().clamp(0, 255);
      final g = (yp - 0.344136 * (up - 128) - 0.714136 * (vp - 128))
          .round()
          .clamp(0, 255);
      final b = (yp + 1.772 * (up - 128)).round().clamp(0, 255);

      rgb.setPixelRgb(x, y, r, g, b);
    }
  }

  final resized = img.copyResize(
    rgb,
    width: targetWidth,
    height: targetHeight,
    interpolation: img.Interpolation.linear,
  );

  return _imageToNormalizedFloat32(resized);
}

Float32List _imageToNormalizedFloat32(img.Image image) {
  final flat = Float32List(image.width * image.height * 3);
  int offset = 0;

  for (int y = 0; y < image.height; y++) {
    for (int x = 0; x < image.width; x++) {
      final pixel = image.getPixel(x, y);
      flat[offset++] = pixel.r / 255.0;
      flat[offset++] = pixel.g / 255.0;
      flat[offset++] = pixel.b / 255.0;
    }
  }

  return flat;
}
