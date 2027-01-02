/// Ordena lo rapeado de corrido como se escribe una canción: un verso por compás
/// de la pista, agrupados en estrofas.
library;

import 'dart:math';

import 'estrofa.dart';
import 'fonetica.dart';

/// Una letra ya ordenada. [pausas] son los versos que abren una estrofa, sin
/// contar el primero.
typedef Letra = ({List<String> versos, Set<int> pausas});

/// Un silencio más largo que esto, en compases, cierra el verso.
const _silencio = 1.3;

/// Lo que pasa entre que termina un verso y se oye, en compases: la demora del
/// reconocimiento. Nadie entra clavado, así que solo es el punto de partida.
const _demora = 0.2;

/// Cuánto puede correrse del compás quien rapea, en décimas de compás.
const _antes = -3, _despues = 9;

/// Las palabras que caben en un verso, con holgura.
const _palabrasPorVerso = 24;

/// Cuántas sílabas se dicen en un compás, a un ritmo cómodo.
const _silabasPorCompas = 12;

/// Lo que cuesta cada verso, para no cortar en una rima de adentro.
const _porVerso = 8;

/// Separa [texto] en versos siguiendo los compases reales de la pista, que
/// empiezan en los números enteros de [llegadas]: cuándo se oyó cada palabra.
///
/// Cada verso cierra al terminar un compás. Como la voz se adelanta o se atrasa,
/// cada cierre puede correrse un poco, y entre los lugares posibles gana el que
/// termina en rima y no deja una frase colgando.
Letra ordenarPorCompases(String texto, List<double> llegadas) {
  final renglones = lineasDe(texto);
  final ps = [for (final r in renglones) ...r.split(RegExp(r'\s+'))];
  if (ps.isEmpty || llegadas.isEmpty) return (versos: const [], pausas: {});
  final n = ps.length;

  // Donde el reconocimiento notó una pausa.
  final respiros = <int>{};
  var van = 0;
  for (final r in renglones) {
    respiros.add(van += r.split(RegExp(r'\s+')).length);
  }

  // Las sílabas que van antes de cada palabra.
  final hasta = [0];
  for (final p in ps) {
    hasta.add(
      hasta.last +
          palabras(p).fold(0, (s, q) => s + analizar(q).silabas.length),
    );
  }

  final llega = _repartir([
    for (var i = 0; i < n; i++) llegadas[min(i, llegadas.length - 1)],
  ], hasta);
  // Cuánto silencio hay antes de la palabra i.
  double calla(int i) => i == 0 || i == n ? 0 : llega[i] - llega[i - 1];

  final cierres = [
    for (var j = 1; j <= n; j++)
      cierreDeVerso(ps, j - 1, hasta, _silabasPorCompas.toDouble()) +
          (respiros.contains(j) ? 6 : 0) +
          15 * min(0.4, calla(j)),
  ];

  const corridas = _despues - _antes + 1;
  const vecinos = 3;
  int lugar(int j, int c, int v) => ((j * corridas) + c) * vecinos + v;
  // El mejor puntaje de cerrar un verso tras j palabras, con la voz corrida c
  // décimas y en uno de los tres compases más cercanos.
  final mejor = List.filled(
    (n + 1) * corridas * vecinos,
    double.negativeInfinity,
  );
  final desde = List.filled(mejor.length, -1);
  final compas = List.filled(mejor.length, 0);

  for (var j = 1; j <= n; j++) {
    final fin = llega[j - 1] + min(0.3, max(0, calla(j))) / 2;
    for (var c = 0; c < corridas; c++) {
      final corrida = (c + _antes) / 10;
      final cerca = (fin - corrida).round();
      for (var v = 0; v < vecinos; v++) {
        final k = cerca + v - 1;
        if (k < 1) continue;
        final lejos = fin - corrida - k;
        final ajeno = corrida - _demora;
        final suyos = cierres[j - 1] - 60 * lejos * lejos - 12 * ajeno * ajeno;
        final aqui = lugar(j, c, v);
        compas[aqui] = k;
        var callado = 0.0;
        for (var i = j - 1; i >= max(0, j - _palabrasPorVerso); i--) {
          // Un verso no cruza un silencio largo, y uno mediano le cuesta.
          if (i + 1 < j) {
            if (calla(i + 1) > _silencio) break;
            callado += max(0, calla(i + 1) - 0.4);
          }
          final silabas = hasta[j] - hasta[i];
          final largo = silabas < 5
              ? 3.0 * (5 - silabas) * (5 - silabas)
              : 1.5 * pow(max(0, silabas - 16), 2);
          // Ni dura mucho menos que su compás.
          final dura =
              fin - llega[i] + (hasta[i + 1] - hasta[i]) / _silabasPorCompas;
          final breve = max(0, 0.7 - dura);
          final base =
              suyos - largo - 80 * breve * breve - 20 * callado - _porVerso;
          if (i == 0) {
            if (base > mejor[aqui]) {
              mejor[aqui] = base;
              desde[aqui] = -1;
            }
            continue;
          }
          final tanda = calla(i) > _silencio;
          for (
            var d = tanda ? 0 : max(0, c - 2);
            d < (tanda ? corridas : min(corridas, c + 3));
            d++
          ) {
            final cambia = (c - d) / 10;
            for (var w = 0; w < vecinos; w++) {
              final antes = lugar(i, d, w);
              final previo = mejor[antes];
              if (previo == double.negativeInfinity) continue;
              // Un compás, un verso; si se salta alguno, tiene que ser callado.
              final salta = k - compas[antes] - 1;
              if (salta < 0) continue;
              final sobran = max(0, salta - calla(i).round());
              final puntos =
                  previo +
                  base -
                  10 * sobran -
                  (tanda ? 0 : 80 * cambia * cambia);
              if (puntos <= mejor[aqui]) continue;
              mejor[aqui] = puntos;
              desde[aqui] = antes;
            }
          }
        }
      }
    }
  }

  var ultimo = lugar(n, 0, 0);
  for (var e = ultimo; e < mejor.length; e++) {
    if (mejor[e] > mejor[ultimo]) ultimo = e;
  }
  // Más palabras que compases, todas juntas: se ordena sin la pista.
  if (mejor[ultimo] == double.negativeInfinity) {
    final versos = partirVersos(ps.join(' '));
    return (versos: versos, pausas: pausasDeEstrofa(versos));
  }
  final versos = <String>[];
  final lugares = <int>[];
  for (var e = ultimo, fin = n; e >= 0; e = desde[e]) {
    final previo = desde[e];
    final inicio = previo < 0 ? 0 : previo ~/ (corridas * vecinos);
    versos.add(ps.sublist(inicio, fin).join(' '));
    lugares.add(compas[e] - 1);
    fin = inicio;
  }
  final quedan = [
    for (final (i, v) in versos.reversed.indexed)
      if (palabras(v).isNotEmpty)
        (_redactar(v), lugares[versos.length - 1 - i]),
  ];
  final letra = [for (final (v, _) in quedan) v];
  return (
    versos: letra,
    pausas: pausasDeEstrofa(letra, compases: [for (final (_, k) in quedan) k]),
  );
}

/// El reconocimiento entrega varias palabras de una vez, cuando ya se dijeron:
/// las reparte hacia atrás, al ritmo en que se habla.
List<double> _repartir(List<double> llegadas, List<int> hasta) {
  final salida = [...llegadas];
  for (var i = 0; i < salida.length;) {
    var j = i + 1;
    while (j < salida.length && llegadas[j] - llegadas[i] < 0.02) {
      j++;
    }
    final junto = hasta[j] - hasta[i];
    if (j - i > 1 && junto > 0) {
      // Caben desde lo último que se había oído.
      final hueco = i == 0 ? llegadas[i] : llegadas[i] - llegadas[i - 1];
      final paso = min(1 / _silabasPorCompas, max(0, hueco) / junto);
      for (var m = i; m < j; m++) {
        salida[m] = llegadas[i] - paso * (hasta[j] - hasta[m + 1]);
      }
    }
    i = j;
  }
  return salida;
}

/// Palabras que nunca son un nombre propio.
final _comunes = {
  ...enlaces, 'esto', 'eso', 'esa', 'ese', 'esos', 'esas', 'estos', 'estas',
  'asi', 'ya', 'hoy', 'aqui', 'ahora', 'todo', 'todos', 'nada', 'entonces', //
};

/// Cada verso empieza con mayúscula. Las que el reconocimiento puso en medio,
/// donde creyó que empezaba una frase, se quitan.
String _redactar(String verso) {
  final ps = verso.split(' ');
  for (var i = 1; i < ps.length; i++) {
    final baja = ps[i].toLowerCase();
    if (_comunes.contains(sinMarcas(palabras(baja).firstOrNull ?? ''))) {
      ps[i] = baja;
    }
  }
  final junto = ps.join(' ');
  return '${junto[0].toUpperCase()}${junto.substring(1)}';
}

/// Qué versos abren una estrofa. Se prefieren de a cuatro, sin separar dos que
/// riman. Con [compases], el lugar de cada verso en la pista, también se busca
/// que empiecen donde la base da la vuelta, y un silencio separa.
Set<int> pausasDeEstrofa(List<String> versos, {List<int>? compases}) {
  final n = versos.length;
  if (n < 5 && compases == null) return {};
  final finales = [for (final v in versos) palabras(v).lastOrNull ?? ''];
  bool riman(int a, int b) =>
      a >= 0 &&
      b < n &&
      finales[a] != finales[b] &&
      tipoDeRima(finales[a], finales[b]) != null;

  // Qué tan bien queda un espacio antes del verso i.
  double espacio(int i) {
    var puntos = 0.0;
    if (compases != null) {
      if (compases[i] - compases[i - 1] > 1) puntos += 6;
      if (compases[i] % 4 == 0) puntos += 2;
    }
    if (riman(i - 1, i) && !(riman(i - 2, i - 1) && riman(i, i + 1))) {
      puntos -= 4;
    }
    if (riman(i - 2, i) && !riman(i - 1, i)) puntos -= 2;
    return puntos;
  }

  double tamano(int versos) => switch (versos) {
    4 => 0,
    2 => -4,
    3 || 5 || 6 => -3,
    1 => -7,
    _ => double.negativeInfinity,
  };

  final mejor = [0.0, for (var i = 0; i < n; i++) double.negativeInfinity];
  final desde = List.filled(n + 1, 0);
  for (var j = 1; j <= n; j++) {
    for (var i = max(0, j - 6); i < j; i++) {
      final puntos = mejor[i] + tamano(j - i) + (i == 0 ? 0 : espacio(i));
      if (puntos <= mejor[j]) continue;
      mejor[j] = puntos;
      desde[j] = i;
    }
  }
  return {for (var i = desde[n]; i > 0; i = desde[i]) i};
}

/// Los [versos] con un renglón en blanco entre estrofas.
String escribirLetra(List<String> versos, Set<int> pausas) =>
    [for (final (i, v) in versos.indexed) pausas.contains(i) ? '\n$v' : v]
        .join('\n');

/// Lo escrito a mano: cada renglón es un verso, y un renglón en blanco separa
/// estrofas. Si no dejó ninguno, se agrupan solas.
Letra leerLetra(String texto) {
  final versos = <String>[];
  final pausas = <int>{};
  for (final bloque in texto.split(RegExp(r'\n[^\S\n]*\n'))) {
    final suyos = [
      for (final v in partirVersos(bloque))
        if (palabras(v).isNotEmpty) v,
    ];
    if (suyos.isEmpty) continue;
    if (versos.isNotEmpty) pausas.add(versos.length);
    versos.addAll(suyos);
  }
  return (
    versos: versos,
    pausas: pausas.isEmpty ? pausasDeEstrofa(versos) : pausas,
  );
}
