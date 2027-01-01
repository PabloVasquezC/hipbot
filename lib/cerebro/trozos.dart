/// Un verso pintado, listo para pasarlo a la portada web.
library;

import 'pares.dart';

/// [texto] partido en trozos: lo que rima lleva el nombre de su timbre. Si dos
/// tramos ocupan el mismo lugar vale el último, como en `lib/widgets/verso.dart`.
List<List<String?>> trozos(String texto, List<Tramo> tramos) {
  final lugares = {for (final t in tramos) t.inicio: t};
  final trozos = <List<String?>>[];
  var hasta = 0;
  for (final inicio in lugares.keys.toList()..sort()) {
    final t = lugares[inicio]!;
    if (inicio < hasta) continue;
    if (inicio > hasta) trozos.add([texto.substring(hasta, inicio), null]);
    trozos.add([texto.substring(inicio, t.fin), t.timbre.name]);
    hasta = t.fin;
  }
  if (hasta < texto.length) trozos.add([texto.substring(hasta), null]);
  return trozos;
}
