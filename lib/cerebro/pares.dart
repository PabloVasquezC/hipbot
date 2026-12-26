/// Empareja las sílabas que riman entre dos líneas, para pintarlas.
library;

import 'dart:math';

import 'fonetica.dart';

/// Un trozo de texto que rima. Los que llevan el mismo [par] en las dos líneas
/// suenan juntos; 0 es la última sílaba.
typedef Tramo = ({int inicio, int fin, int par});

typedef _Silaba = ({int inicio, int fin, String vocal});

final _trozo = RegExp(
  '[a-záéíóúüñ\u0300-\u036f]+|[0-9]+',
  caseSensitive: false,
);

/// Las sílabas de una línea tal como está escrita, y cuántas hay desde el
/// último acento hasta el final.
(List<_Silaba>, int) _silabear(String linea, String Function(String) tildar) {
  final salida = <_Silaba>[];
  var cola = 0;
  String? previa;
  var faltan = palabras(linea)
      .where((p) => analizar(p).vocales.isNotEmpty)
      .length;
  for (final m in _trozo.allMatches(linea)) {
    final ps = palabras(m[0]!);
    for (final p in ps) {
      final palabra = tildar(p), sonido = analizar(palabra);
      if (sonido.vocales.isEmpty) continue;
      // Un número, «holaaaa» o «flow» no se escriben como suenan: ahí se toma
      // la palabra entera.
      final cortes = palabra.length == m[0]!.length
          ? cortesDeSilaba(palabra)
          : null;
      faltan--;
      // En «casa entera», «sa en» se dice como una sola sílaba.
      final sinalefa =
          previa != null &&
          !(faltan == 0 && sonido.tonica == 0) &&
          seUnen(previa, palabra);
      previa = palabra;
      for (final (i, vocal) in sonido.vocales.indexed) {
        final fin = cortes != null && i + 1 < cortes.length
            ? m.start + cortes[i + 1]
            : m.end;
        final inicio = i == 0 && sinalefa
            ? salida.removeLast().inicio
            : m.start + (cortes?[i] ?? 0);
        salida.add((inicio: inicio, fin: fin, vocal: vocal));
      }
      cola = sonido.silabas.length - sonido.tonica;
    }
  }
  return (salida, cola);
}

/// Las sílabas de [a] y de [b] que riman entre sí, contando desde el final.
/// Vacío si las líneas no riman.
(List<Tramo>, List<Tramo>) parear(
  String a,
  String b, {
  String Function(String) tildar = ponerTilde,
}) {
  final (silabasA, colaA) = _silabear(a, tildar);
  final (silabasB, colaB) = _silabear(b, tildar);
  final tramosA = <Tramo>[], tramosB = <Tramo>[];
  if (silabasA.isEmpty || silabasB.isEmpty) return (tramosA, tramosB);

  void unir(int i, int j) {
    final x = silabasA[silabasA.length - 1 - i];
    final y = silabasB[silabasB.length - 1 - j];
    final par = tramosA.length;
    tramosA.add((inicio: x.inicio, fin: x.fin, par: par));
    tramosB.add((inicio: y.inicio, fin: y.fin, par: par));
  }

  String vocal(List<_Silaba> s, int i) => s[s.length - 1 - i].vocal;
  bool iguales(int i, int j) => vocal(silabasA, i) == vocal(silabasB, j);
  bool finales() {
    final x = vocal(silabasA, 0), y = vocal(silabasB, 0);
    return (vocalCercana[x] ?? x) == (vocalCercana[y] ?? y);
  }

  if (colaA != colaB) {
    // Rápido y repítemelo: calzan el acento y la última sílaba.
    if (min(colaA, colaB) > 1 && finales() && iguales(colaA - 1, colaB - 1)) {
      unir(0, 0);
      unir(colaA - 1, colaB - 1);
    }
    return (tramosA, tramosB);
  }
  if (!iguales(colaA - 1, colaA - 1) || (colaA > 1 && !finales())) {
    return (tramosA, tramosB);
  }
  final largo = min(silabasA.length, silabasB.length);
  for (var i = 0; i < largo; i++) {
    if (iguales(i, i) || (i == 0 && colaA > 1)) {
      unir(i, i);
    } else if (i >= colaA) {
      // Antes del acento, la rima llega hasta la primera que no calza.
      break;
    }
  }
  return (tramosA, tramosB);
}
