import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// El reloj de la batalla: «3, 2, 1» en los tiempos 2, 3 y 4, «¡Tiempo!» en el 1,
/// que es donde se entra, y después una barra por línea, que se llena en un
/// compás, con los segundos que quedan.
class Marcha extends StatelessWidget {
  const Marcha(
    this.compases, {
    super.key,
    required this.compas,
    required this.lineas,
    this.cuenta = false,
    this.rival,
  });

  /// Los compases que se han oído desde la primera línea, negativos si aún no
  /// empieza, o null si no se sabe.
  final ValueListenable<double?> compases;

  /// Lo que dura un compás, en segundos.
  final double compas;

  /// Cero si el turno no tiene límite.
  final int lineas;

  /// Si antes del turno suena la cuenta.
  final bool cuenta;

  /// Quién rapea, o null si es el usuario.
  final String? rival;

  static const _cuenta = ['', '3', '2', '1'];

  @override
  Widget build(BuildContext context) {
    final c = Colores.de(context);
    return ValueListenableBuilder(
      valueListenable: compases,
      builder: (_, van, _) {
        final entra = cuenta && rival == null && (van ?? -1) >= 0;
        if (van == null || van < 0 || entra && van < 0.25) {
          // Antes de sonar, la cuenta espera sin mostrar nada.
          final palabra = van == null || rival != null
              ? ''
              : entra
              ? '¡Tiempo!'
              : !cuenta
              ? '¡Te toca!'
              : van < -1
              ? ''
              : _cuenta[((van + 1) * 4).floor()];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                palabra,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Barlow Condensed',
                  fontWeight: FontWeight.w600,
                  fontSize: 64,
                  height: 1.1,
                  color: c.rima,
                ),
              ),
            ),
          );
        }
        if (lineas == 0) return const SizedBox.shrink();
        final linea = min(lineas, van.floor() + 1);
        final faltan = max(0, lineas - van) * compas;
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
                      rival == null
                          ? 'Línea $linea de $lineas'
                          : '$rival, línea $linea de $lineas',
                      style: TextStyle(fontSize: 16, color: color),
                    ),
                  ),
                  Text(
                    quedan == 0 ? '¡Tiempo!' : '$quedan s',
                    style: TextStyle(
                      fontFamily: 'Barlow Condensed',
                      fontWeight: FontWeight.w600,
                      fontSize: 26,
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
                        minHeight: 4,
                        color: color,
                        backgroundColor: c.borde,
                        borderRadius: BorderRadius.circular(2),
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
