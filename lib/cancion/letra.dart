/// La letra de una canción, palabra por palabra como la va entregando la
/// transcripción, y cómo se separa en versos.
library;

import '../cerebro/fonetica.dart';
import '../cerebro/rimario.dart' show atonas;

/// Una palabra y el segundo de la canción en que empieza y termina.
class Dicha {
  const Dicha(this.texto, this.desde, this.hasta);

  final String texto;
  final double desde;
  final double hasta;
}

/// Un verso de la canción.
class Linea {
  const Linea(this.palabras);

  final List<Dicha> palabras;

  String get texto => [for (final p in palabras) p.texto].join(' ');
  double get desde => palabras.first.desde;
  double get hasta => palabras.last.hasta;
}

/// La letra que va llegando por partes, ya separada en versos.
class Letra {
  final _dichas = <Dicha>[];
  List<Linea> lineas = const [];

  /// Suma [nuevas] palabras. Los versos que empezaron antes del segundo [visto]
  /// ya están en pantalla, así que no se vuelven a cortar, salvo el último si
  /// todavía le podían faltar palabras.
  void sumar(List<Dicha> nuevas, {double visto = -1}) {
    _dichas.addAll(sinInventos(nuevas));
    final fijas = [
      for (final l in lineas)
        if (l.desde <= visto && (l != lineas.last || l.hasta <= visto)) l,
    ];
    final van = fijas.fold(0, (n, l) => n + l.palabras.length);
    lineas = [...fijas, ...partirCancion(_dichas.sublist(van))];
  }
}

/// Lo que el modelo escribe cuando no oye a nadie: lo aprendió de los subtítulos
/// de internet.
final _inventos = RegExp(
  r'(subtitulos (realizados |creados )?por( la comunidad de)?|amara ?org|'
  r'suscribete( al canal)?|gracias por ver( el video)?)',
);

/// Saca de [dichas] lo que nadie cantó, y lo que se quedó repitiendo.
List<Dicha> sinInventos(List<Dicha> dichas) {
  final limpias = [
    for (final d in dichas)
      if (palabras(d.texto).isNotEmpty) d,
  ];
  // Cada palabra, y dónde empieza en el texto corrido.
  final texto = StringBuffer();
  final lugares = <int>[];
  final normales = <String>[];
  for (final d in limpias) {
    final normal = sinMarcas(palabras(d.texto).join(' ').toLowerCase());
    lugares.add(texto.length);
    normales.add(normal);
    texto.write('$normal ');
  }
  final malas = _inventos.allMatches('$texto').toList();
  var veces = 0;
  return [
    for (final (i, d) in limpias.indexed)
      if (!malas.any((m) => lugares[i] >= m.start && lugares[i] < m.end))
        if ((veces = i > 0 && normales[i] == normales[i - 1] ? veces + 1 : 1) <=
            _repeticiones)
          d,
  ];
}

/// Una palabra repetida más veces seguidas que esto es el modelo pegado.
const _repeticiones = 6;

/// Lo que puede medir un verso de rap, en sílabas.
const _medidas = [9, 11, 13, 15];

/// Más palabras que estas no caben en un verso.
const _tope = 18;

/// Un silencio que de todas maneras cierra el verso, en segundos.
const _silencio = 1.5;

/// Separa en versos lo que se cantó. Prefiere cortar donde la voz respira,
/// donde la transcripción puso un punto o una mayúscula, y donde cae una rima.
///
/// Cada canción tiene su medida: se queda con la que deja más finales en rima.
List<Linea> partirCancion(List<Dicha> ps) {
  if (ps.isEmpty) return const [];
  final n = ps.length;
  final hasta = [0];
  final claves = <String?>[];
  for (final p in ps) {
    final suyas = palabras(p.texto);
    hasta.add(
      hasta.last + suyas.fold(0, (van, q) => van + analizar(q).silabas.length),
    );
    final ultima = suyas.last;
    claves.add(
      atonas.contains(sinMarcas(ultima)) ? null : analizar(ultima).consonante,
    );
  }

  double pausa(int i) => i + 1 == n ? _silencio : ps[i + 1].desde - ps[i].hasta;
  double cierre(int i, int medida) {
    var puntos = claves[i] == null ? -25.0 : 0.0;
    if (RegExp(r'[,.;:!?…]$').hasMatch(ps[i].texto)) puntos += 10;
    puntos += (pausa(i) * 30).clamp(0, 18);
    if (i + 1 < n && _mayuscula(ps[i + 1].texto)) puntos += 14;
    for (var j = i - 1; j >= 0; j--) {
      final lejos = hasta[i + 1] - hasta[j + 1];
      if (lejos > medida * 2.6) break;
      if (_rima(claves, ps, i, j) && lejos > medida / 2) return puntos + 15;
    }
    for (var j = i + 1; j < n; j++) {
      final lejos = hasta[j + 1] - hasta[i + 1];
      if (lejos > medida * 2.6) break;
      if (_rima(claves, ps, i, j) && lejos > medida / 2) return puntos + 15;
    }
    return puntos;
  }

  (double, List<Linea>) partir(int medida) {
    final cierres = [for (var i = 0; i < n; i++) cierre(i, medida)];
    final mejor = [0.0, for (var i = 0; i < n; i++) double.negativeInfinity];
    final desde = List.filled(n + 1, 0);
    for (var j = 1; j <= n; j++) {
      for (var i = j - 1; i >= 0 && j - i <= _tope; i--) {
        // Nadie canta un verso con un silencio largo al medio.
        if (i < j - 1 && pausa(i) > _silencio) break;
        final desvio = hasta[j] - hasta[i] - medida;
        final puntos = mejor[i] + cierres[j - 1] - desvio * desvio * 0.5;
        if (puntos <= mejor[j]) continue;
        mejor[j] = puntos;
        desde[j] = i;
      }
    }
    final lineas = <Linea>[];
    var suma = 0.0;
    for (var j = n; j > 0; j = desde[j]) {
      lineas.add(Linea(ps.sublist(desde[j], j)));
      suma += cierres[j - 1];
    }
    return (suma / lineas.length, lineas.reversed.toList());
  }

  return [for (final m in _medidas) partir(m)]
      .reduce((a, b) => b.$1 > a.$1 ? b : a)
      .$2;
}

bool _mayuscula(String palabra) {
  final letra = palabra.replaceFirst(RegExp(r'^[^\wáéíóúüñÁÉÍÓÚÜÑ]+'), '');
  return letra.isNotEmpty && letra[0] != letra[0].toLowerCase();
}

bool _rima(List<String?> claves, List<Dicha> ps, int i, int j) =>
    claves[i] != null &&
    claves[i] == claves[j] &&
    sinMarcas(ps[i].texto.toLowerCase()) !=
        sinMarcas(ps[j].texto.toLowerCase());
