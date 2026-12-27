import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// El reloj del turno: «3, 2, 1, ¡Tiempo!» y después una barra por línea, que se
/// llena en un compás, con los segundos que quedan.
class Marcha extends StatelessWidget {
  const Marcha(
    this.golpes, {
    super.key,
    required this.golpe,
    required this.lineas,
  });

  /// Los golpes que se han oído desde el «tres», o null si aún no se cuenta.
  final ValueListenable<double?> golpes;

  /// Lo que dura un golpe.
  final Duration golpe;

  /// Cero si después de la cuenta el turno no tiene límite.
  final int lineas;

  static const _cuenta = ['3', '2', '1', '¡Tiempo!'];

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return ValueListenableBuilder(
      valueListenable: golpes,
      builder: (_, van, _) {
        final compas = (van ?? -1) / 4;
        if (compas < 1) {
          // Antes de sonar, la cuenta espera sin mostrar nada.
          final palabra = compas < 0 ? '' : _cuenta[(compas * 4).floor()];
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
        final hechas = compas - 1;
        final linea = min(lineas, hechas.floor() + 1);
        final faltan = max(0, lineas - hechas) * 4 * golpe.inMicroseconds / 1e6;
        final quedan = faltan.ceil();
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
                        value: (hechas - i).clamp(0, 1),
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
