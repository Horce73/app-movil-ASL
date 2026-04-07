import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:hand_landmarker/hand_landmarker.dart' as hand;

import '../../../../services/asl_landmark_inference_service.dart';

class AlphabetLearningScreen extends StatefulWidget {
  const AlphabetLearningScreen({super.key});

  @override
  State<AlphabetLearningScreen> createState() => _AlphabetLearningScreenState();
}

class _AlphabetLearningScreenState extends State<AlphabetLearningScreen> {
  final AslLandmarkInferenceService _inferenceService =
      AslLandmarkInferenceService();

  hand.HandLandmarkerPlugin? _handLandmarker;
  CameraController? _cameraController;

  bool _modelReady = false;
  bool _cameraReady = false;
  bool _recognitionEnabled = true;
  int _inferenceIntervalMs = 260;
  double _minPredictionConfidence = 0.62;
  int _stabilityWindow = 5;
  bool _preferLettersOnly = true;
  bool _isStreaming = false;
  bool _isDetecting = false;

  List<AslPrediction> _predictions = const [];
  final List<AslPrediction> _recentTopPredictions = <AslPrediction>[];
  AslPrediction? _stablePrediction;
  String _targetLetter = 'A';
  String? _errorText;

  DateTime _lastInferenceAt = DateTime.fromMillisecondsSinceEpoch(0);

  static const List<String> _letters = [
    'A',
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    'I',
    'J',
    'K',
    'L',
    'M',
    'N',
    'O',
    'P',
    'Q',
    'R',
    'S',
    'T',
    'U',
    'V',
    'W',
    'X',
    'Y',
    'Z',
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await _loadModel();
    await _initializeCamera();
    _initializeHandLandmarker();
    await _syncStreamState();
  }

  Future<void> _loadModel() async {
    try {
      await _inferenceService.load();
      if (!mounted) {
        return;
      }
      setState(() {
        _modelReady = true;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = '$error';
      });
    }
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty || !mounted) {
        return;
      }

      final selectedCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.low,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _cameraReady = true;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _cameraReady = false;
        _errorText = 'No se pudo inicializar la camara.';
      });
    }
  }

  void _initializeHandLandmarker() {
    try {
      _handLandmarker = hand.HandLandmarkerPlugin.create(
        numHands: 1,
        minHandDetectionConfidence: 0.45,
        delegate: hand.HandLandmarkerDelegate.gpu,
      );
    } catch (_) {
      _handLandmarker = hand.HandLandmarkerPlugin.create(
        numHands: 1,
        minHandDetectionConfidence: 0.45,
        delegate: hand.HandLandmarkerDelegate.cpu,
      );
    }
  }

  Future<void> _syncStreamState() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final shouldStream = _recognitionEnabled && _cameraReady && _modelReady;
    if (shouldStream && !_isStreaming) {
      await controller.startImageStream(_onCameraImage);
      if (!mounted) {
        return;
      }
      setState(() {
        _isStreaming = true;
        _errorText = null;
      });
      return;
    }

    if (!shouldStream && _isStreaming) {
      await controller.stopImageStream();
      if (!mounted) {
        return;
      }
      setState(() {
        _isStreaming = false;
      });
    }
  }

  void _onCameraImage(CameraImage image) {
    if (!_recognitionEnabled || _isDetecting) {
      return;
    }

    final plugin = _handLandmarker;
    final controller = _cameraController;
    if (plugin == null || controller == null) {
      return;
    }

    final now = DateTime.now();
    if (now.difference(_lastInferenceAt) <
        Duration(milliseconds: _inferenceIntervalMs)) {
      return;
    }
    _lastInferenceAt = now;

    _isDetecting = true;
    try {
      final hands = plugin.detect(
        image,
        controller.description.sensorOrientation,
      );
      if (!mounted) {
        return;
      }

      if (hands.isEmpty) {
        setState(() {
          _predictions = const [];
          _stablePrediction = null;
          _errorText = null;
        });
        return;
      }

      final landmarks = hands.first.landmarks;

      // El modelo se entreno con landmarks crudos de MediaPipe.
      final top3 = _inferenceService.inferFromLandmarks(landmarks);
      final filteredTop3 = _filterPredictions(top3);
      _updateStablePrediction(filteredTop3);

      setState(() {
        _predictions = filteredTop3;
        _errorText = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = 'Fallo en reconocimiento: $error';
      });
    } finally {
      _isDetecting = false;
    }
  }

  void _nextTargetLetter() {
    final current = _letters.indexOf(_targetLetter);
    final next = (current + 1) % _letters.length;
    setState(() {
      _targetLetter = _letters[next];
    });
  }

  void _randomTargetLetter() {
    final seed = DateTime.now().millisecondsSinceEpoch;
    final index = seed % _letters.length;
    setState(() {
      _targetLetter = _letters[index];
    });
  }

  String _referenceAssetFor(String letter) {
    return 'assets/reference_letters/${letter}_test.jpg';
  }

  String _tipForLetter(String letter) {
    switch (letter) {
      case 'A':
        return 'Pulgar al costado y dedos cerrados en puno.';
      case 'B':
        return 'Palma frontal, cuatro dedos arriba y pulgar cruzado.';
      case 'C':
        return 'Forma una C amplia con todos los dedos curvados.';
      case 'D':
        return 'Indice arriba y el resto cerrados.';
      case 'F':
        return 'Une pulgar e indice en un aro y extiende los demas.';
      default:
        return 'Compara tu mano con la referencia y busca estabilidad de la prediccion.';
    }
  }

  bool _isAlphabetLabel(String label) {
    return RegExp(r'^[A-Z]$').hasMatch(label.toUpperCase());
  }

  List<AslPrediction> _filterPredictions(List<AslPrediction> predictions) {
    if (!_preferLettersOnly) {
      return predictions;
    }

    final letterPredictions = predictions
        .where((prediction) => _isAlphabetLabel(prediction.label))
        .toList();

    return letterPredictions.isEmpty ? predictions : letterPredictions;
  }

  void _updateStablePrediction(List<AslPrediction> predictions) {
    if (predictions.isEmpty) {
      return;
    }

    final top = predictions.first;
    if (top.probability < _minPredictionConfidence) {
      return;
    }

    _recentTopPredictions.add(top);
    if (_recentTopPredictions.length > _stabilityWindow) {
      _recentTopPredictions.removeAt(0);
    }

    final scoreByLabel = <String, double>{};
    final countByLabel = <String, int>{};
    for (final prediction in _recentTopPredictions) {
      scoreByLabel[prediction.label] =
          (scoreByLabel[prediction.label] ?? 0) + prediction.probability;
      countByLabel[prediction.label] =
          (countByLabel[prediction.label] ?? 0) + 1;
    }

    String? bestLabel;
    double bestScore = -1;
    scoreByLabel.forEach((label, score) {
      if (score > bestScore) {
        bestScore = score;
        bestLabel = label;
      }
    });

    if (bestLabel == null) {
      return;
    }

    final avgConfidence = bestScore / (countByLabel[bestLabel] ?? 1);
    _stablePrediction = AslPrediction(
      label: bestLabel!,
      probability: avgConfidence,
    );
  }

  Widget _buildAlignedCameraPreview() {
    final controller = _cameraController;
    if (!_cameraReady ||
        controller == null ||
        !controller.value.isInitialized) {
      return Container(
        color: const Color(0xFFE2ECEB),
        alignment: Alignment.center,
        child: const Text(
          'Camara no disponible',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF45615E),
          ),
        ),
      );
    }

    final previewSize = controller.value.previewSize;
    if (previewSize == null) {
      return CameraPreview(controller);
    }

    final width = previewSize.width;
    final height = previewSize.height;

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: width,
          height: height,
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  @override
  void dispose() {
    final controller = _cameraController;
    if (controller != null && controller.value.isStreamingImages) {
      unawaited(controller.stopImageStream());
    }
    unawaited(controller?.dispose());
    _handLandmarker?.dispose();
    _inferenceService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final top1 =
        _stablePrediction ??
        (_predictions.isNotEmpty ? _predictions.first : null);
    final matchesTarget =
        top1 != null && top1.label.toUpperCase() == _targetLetter.toUpperCase();

    return Scaffold(
      appBar: AppBar(title: const Text('Aprender abecedario')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF5FBFB), Color(0xFFEAF4F3)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: const Color(0xFF0B8A83),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Practica del alfabeto ASL',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile.adaptive(
                    value: _recognitionEnabled,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: Colors.white,
                    activeTrackColor: const Color(0x4DFFFFFF),
                    inactiveThumbColor: const Color(0xFFE1EBEA),
                    title: const Text(
                      'Activar reconocimiento',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onChanged: (value) async {
                      setState(() {
                        _recognitionEnabled = value;
                      });
                      await _syncStreamState();
                    },
                  ),
                ],
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3EE),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFFBBA5)),
                ),
                child: Text(
                  _errorText!,
                  style: const TextStyle(color: Color(0xFFB03A1C)),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vista de practica en tiempo real',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 3 / 4,
                        child: _buildAlignedCameraPreview(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Prediccion: ${top1?.label ?? '-'}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      top1 == null
                          ? 'Confianza: -'
                          : 'Confianza: ${(top1.probability * 100).toStringAsFixed(2)}%',
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isStreaming
                          ? 'Estado: reconocimiento activo'
                          : 'Estado: reconocimiento pausado',
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Letra objetivo: $_targetLetter',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (top1 != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: matchesTarget
                                  ? const Color(0xFFE8F8EE)
                                  : const Color(0xFFFFF4E8),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              matchesTarget ? 'Correcta' : 'Sigue practicando',
                              style: TextStyle(
                                color: matchesTarget
                                    ? const Color(0xFF1E7A3A)
                                    : const Color(0xFF9A5A00),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        _referenceAssetFor(_targetLetter),
                        height: 170,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _tipForLetter(_targetLetter),
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: _nextTargetLetter,
                          icon: const Icon(Icons.skip_next),
                          label: const Text('Siguiente letra'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _randomTargetLetter,
                          icon: const Icon(Icons.shuffle),
                          label: const Text('Aleatoria'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Top 3 predicciones',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_predictions.isEmpty)
                      const Text(
                        'Sin resultados. Coloca tu mano en el encuadre.',
                      )
                    else
                      ..._predictions.map((prediction) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(child: Text(prediction.label)),
                              Text(
                                '${(prediction.probability * 100).toStringAsFixed(2)}%',
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
