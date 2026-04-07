import 'package:flutter/material.dart';

import '../../../../core/landmarks/hand_landmarks.dart';
import '../../../../core/widgets/hand_landmark_overlay.dart';

class BasicGesturesScreen extends StatefulWidget {
  const BasicGesturesScreen({super.key});

  @override
  State<BasicGesturesScreen> createState() => _BasicGesturesScreenState();
}

class _BasicGesturesScreenState extends State<BasicGesturesScreen> {
  bool _showLandmarks = true;
  int _selectedGesture = 0;

  static const List<_GestureLesson> _lessons = [
    _GestureLesson(
      title: 'Hola',
      description: 'Mano abierta, palma al frente y movimiento lateral suave.',
      hint: 'Manten la muneca relajada para que el gesto se vea natural.',
      preset: HandPosePreset.openHand,
    ),
    _GestureLesson(
      title: 'Gracias',
      description: 'Dedos juntos cerca del menton y movimiento hacia adelante.',
      hint: 'Empieza cerca de la barbilla y separa la mano hacia el frente.',
      preset: HandPosePreset.flat,
    ),
    _GestureLesson(
      title: 'Por favor',
      description: 'Palma sobre el pecho con movimiento circular corto.',
      hint: 'Traza un pequeno circulo en sentido horario.',
      preset: HandPosePreset.flat,
    ),
    _GestureLesson(
      title: 'Si',
      description: 'Puno que sube y baja como un asentimiento.',
      hint: 'Mantiene el pulgar por fuera para mayor claridad.',
      preset: HandPosePreset.fist,
    ),
    _GestureLesson(
      title: 'No',
      description: 'Indice y medio juntos se cierran hacia el pulgar.',
      hint: 'Empieza con dos dedos extendidos y cierralos en pinza.',
      preset: HandPosePreset.pinch,
    ),
    _GestureLesson(
      title: 'Ayuda',
      description: 'Puno sobre palma abierta, ambos se elevan en conjunto.',
      hint: 'Coordina ambas manos lentamente para fijar el patron.',
      preset: HandPosePreset.fist,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final lesson = _lessons[_selectedGesture];
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Gestos basicos')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFDF9F2), Color(0xFFF6EFE3)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [Color(0xFFB45309), Color(0xFF7C2D12)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Comunicate con gestos diarios',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Selecciona un gesto y usa la guia visual para memorizar la posicion de cada dedo.',
                    style: TextStyle(color: Color(0xFFFFE9D6), height: 1.35),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile.adaptive(
                    value: _showLandmarks,
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: Colors.white,
                    activeTrackColor: const Color(0x4DFFFFFF),
                    title: const Text(
                      'Mostrar landmarks',
                      style: TextStyle(color: Colors.white),
                    ),
                    onChanged: (value) {
                      setState(() {
                        _showLandmarks = value;
                      });
                    },
                  ),
                ],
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
                      lesson.title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(lesson.description),
                    const SizedBox(height: 8),
                    Text(
                      'Tip: ${lesson.hint}',
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF101827),
                                    Color(0xFF1F3B5B),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              alignment: Alignment.bottomCenter,
                              child: const Padding(
                                padding: EdgeInsets.all(12),
                                child: Text(
                                  'Guia visual de mano',
                                  style: TextStyle(color: Color(0xFFBED9FF)),
                                ),
                              ),
                            ),
                            if (_showLandmarks)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: HandLandmarkOverlay(
                                    preset: lesson.preset,
                                    mirrored: true,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            ..._lessons.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;
              final isSelected = _selectedGesture == index;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    selected: isSelected,
                    title: Text(item.title),
                    subtitle: Text(item.description),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      setState(() {
                        _selectedGesture = index;
                      });
                    },
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _GestureLesson {
  const _GestureLesson({
    required this.title,
    required this.description,
    required this.hint,
    required this.preset,
  });

  final String title;
  final String description;
  final String hint;
  final HandPosePreset preset;
}
