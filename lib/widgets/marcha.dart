import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// El reloj del turno: «3, 2, 1, ¡Tiempo!» y después una barra por línea, que se
/// llena en un compás, con los segundos que quedan.
class Marcha extends StatelessWidget {
  const Marcha(this.reloj, {super.key, required this.lineas});

  /// Va de 0 a 1 en un compás de cuenta más uno por línea.
  final AnimationController reloj;

  /// Cero si después de la cuenta el turno no tiene límite.
  final int lineas;

  static const _cuenta = ['3', '2', '1', '¡Tiempo!'];

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return AnimatedBuilder(
      animation: reloj,
      builder: (_, _) {
        final compas = reloj.value * (1 + lineas);
        if (compas < 1) {
          // Antes de sonar, la cuenta espera sin mostrar nada.
          final palabra = reloj.isAnimating
              ? _cuenta[min(3, (compas * 4).floor())]
              : '';
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                palabra,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Bowlby One',
                  fontSize: 44,
                  height: 1.1,
                  color: c.rima,
                ),
              ),
            ),
          );
        }
        if (lineas == 0) return const SizedBox.shrink();
        final van = compas - 1;
        final linea = min(lineas, van.floor() + 1);
        final total = (reloj.duration ?? Duration.zero).inMilliseconds / 1000;
        final quedan = ((1 - reloj.value) * total).ceil();
        // En la última línea el reloj avisa con color.
        final color = linea == lineas ? c.rima : c.tinta;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Línea $linea de $lineas',
                      style: TextStyle(fontSize: 16, color: color),
                    ),
                  ),
                  Text(
                    quedan == 0 ? '¡Tiempo!' : '$quedan s',
                    style: TextStyle(
                      fontFamily: 'Bowlby One',
                      fontSize: 22,
                      height: 1.2,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                spacing: 4,
                children: [
                  for (var i = 0; i < lineas; i++)
                    Expanded(
                      child: LinearProgressIndicator(
                        value: (van - i).clamp(0, 1),
                        minHeight: 8,
                        color: color,
                        backgroundColor: c.borde,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
