import 'package:material_ui/material_ui.dart';

import '../cerebro/pares.dart';
import '../tema.dart';

/// Una línea de texto con las sílabas que riman pintadas según cómo suenan: el
/// mismo color es el mismo sonido. Lo que no rima queda como está, y los juegos
/// de palabras van subrayados.
class Verso extends StatelessWidget {
  const Verso(
    this.texto, {
    super.key,
    required this.estilo,
    this.tramos = const [],
  });

  final String texto;
  final TextStyle estilo;
  final List<Tramo> tramos;

  @override
  Widget build(BuildContext context) {
    if (tramos.isEmpty) return Text(texto, style: estilo);
    // Si dos tramos ocupan el mismo lugar, como en «flow» o «20», vale el que
    // suena último.
    final lugares = {for (final t in tramos) t.inicio: t};
    final trozos = <TextSpan>[];
    var hasta = 0;
    for (final inicio in lugares.keys.toList()..sort()) {
      final t = lugares[inicio]!;
      if (inicio < hasta) continue;
      final color = Colores.timbres[t.timbre]!;
      trozos
        ..add(TextSpan(text: texto.substring(hasta, inicio)))
        ..add(
          TextSpan(
            text: texto.substring(inicio, t.fin),
            style: TextStyle(
              color: color,
              decoration: t.juego ? TextDecoration.underline : null,
              decorationColor: color,
              decorationThickness: 2,
            ),
          ),
        );
      hasta = t.fin;
    }
    trozos.add(TextSpan(text: texto.substring(hasta)));
    return Text.rich(
      TextSpan(style: estilo, children: trozos),
      semanticsLabel: texto,
    );
  }
}
