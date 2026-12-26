/// Empareja las sílabas que riman entre dos líneas, para pintarlas.
library;

import 'dart:math';

import 'fonetica.dart';

/// El sonido que le da color a una sílaba: su vocal. Los diptongos con i o con u
/// tienen color propio cuando riman con otro igual (cuerda, acuerda).
enum Timbre {
  a('a'),
  e('e'),
  i('i'),
  o('o'),
  u('u'),
  ue('ue'),
  ie('ie');

  const Timbre(this.nombre);

  final String nombre;

  /// El de un grupo de sílabas que riman, cada una con su núcleo completo y su
  /// vocal principal. Todas llevan el mismo, para que el color siempre diga qué
  /// rima con qué: «canción» y «corazón» van las dos en o.
  factory Timbre.de(Iterable<(String nucleo, String vocal)> silabas) {
    final nucleos = {for (final (nucleo, _) in silabas) nucleo};
    if (nucleos.length == 1 && nucleos.first.length > 1) {
      if (nucleos.first.startsWith('u')) return ue;
      if (nucleos.first.startsWith('i')) return ie;
    }
    final vocales = {for (final (_, vocal) in silabas) vocal};
    // Una i final que rima con e suena como e.
    final manda = vocales.length > 1
        ? vocalCercana[vocales.first] ?? vocales.first
        : vocales.first;
    return values.byName(manda);
  }
}

/// Un trozo de texto que rima. Los que suenan juntos llevan el mismo [timbre].
/// En un [juego], el trozo suena igual a otro cortado en palabras distintas.
typedef Tramo = ({int inicio, int fin, Timbre timbre, bool juego});

/// Las vocales de una sílaba tal como suenan: «ue» en «cuerda».
String nucleoDe(List<Fonema> silaba) => [
  for (final f in silaba)
    if (f.vocal) f.sonido,
].join();

typedef _Silaba = ({int inicio, int fin, String nucleo, String vocal});

/// Lo que se lee como palabra o número en un texto.
final trozoDeTexto = RegExp(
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
  for (final m in trozoDeTexto.allMatches(linea)) {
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
        salida.add((
          inicio: inicio,
          fin: fin,
          nucleo: nucleoDe(sonido.silabas[i]),
          vocal: vocal,
        ));
      }
      cola = sonido.silabas.length - sonido.tonica;
    }
  }
  return (salida, cola);
}

/// Las sílabas de [a] y de [b] que riman entre sí al cerrar, contando desde el
/// final y devueltas en el orden en que se leen. Para las rimas de adentro del verso está `rimario.dart`.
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
    final timbre = Timbre.de([(x.nucleo, x.vocal), (y.nucleo, y.vocal)]);
    tramosA.insert(0, (
      inicio: x.inicio,
      fin: x.fin,
      timbre: timbre,
      juego: false,
    ));
    tramosB.insert(0, (
      inicio: y.inicio,
      fin: y.fin,
      timbre: timbre,
      juego: false,
    ));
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
