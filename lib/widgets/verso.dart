import 'package:material_ui/material_ui.dart';

import '../cerebro/pares.dart';
import '../tema.dart';

/// Una línea de texto con las sílabas que riman pintadas: el mismo color en dos
/// líneas marca las que suenan juntas.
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
    final trozos = <TextSpan>[];
    var hasta = 0;
    // Los tramos vienen desde el final de la línea. Si dos ocupan el mismo
    // lugar, como en «flow», vale el último.
    for (final t
        in [...tramos]..sort((a, b) {
          final orden = a.inicio.compareTo(b.inicio);
          return orden != 0 ? orden : a.par.compareTo(b.par);
        })) {
      if (t.inicio < hasta) continue;
      trozos
        ..add(TextSpan(text: texto.substring(hasta, t.inicio)))
        ..add(
          TextSpan(
            text: texto.substring(t.inicio, t.fin),
            style: TextStyle(
              color: Colores.tintaPar,
              backgroundColor: Colores.pares[t.par % Colores.pares.length],
            ),
          ),
        );
      hasta = t.fin;
    }
    trozos.add(TextSpan(text: texto.substring(hasta)));
    return Text.rich(TextSpan(style: estilo, children: trozos));
  }
}
